//
//  AccountModel.swift
//  ClaudeMeter
//
//  Created by Edd on 2026-03-24.
//

import AppKit
import Foundation
import Observation

/// Per-account model managing usage, session key, and refresh for a single Claude account.
@MainActor
@Observable
final class AccountModel {
    // MARK: - Published State

    var config: AccountConfig {
        didSet {
            guard hasLoadedConfig else { return }
            handleConfigChange(previous: oldValue)
            onConfigChanged()
        }
    }

    var usageData: UsageData?
    var isLoading: Bool = false
    var isRefreshing: Bool = false
    var errorMessage: String?
    var isSetupComplete: Bool = false
    var isReady: Bool = false

    // MARK: - Dependencies

    @ObservationIgnored private let keychainRepository: KeychainRepositoryProtocol
    @ObservationIgnored private let usageService: UsageServiceProtocol
    @ObservationIgnored private let notificationService: NotificationServiceProtocol
    @ObservationIgnored private let keychainAccountName: String

    // MARK: - Private

    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var wakeTask: Task<Void, Never>?
    @ObservationIgnored private var hasLoadedConfig: Bool = false
    @ObservationIgnored private let refreshClock = ContinuousClock()
    @ObservationIgnored private let onConfigChanged: @MainActor () -> Void

    // MARK: - Initialization

    init(
        config: AccountConfig,
        keychainAccountName: String,
        keychainRepository: KeychainRepositoryProtocol = KeychainRepository(),
        usageService: UsageServiceProtocol? = nil,
        notificationService: NotificationServiceProtocol? = nil,
        onConfigChanged: @escaping @MainActor () -> Void = {}
    ) {
        self.config = config
        self.keychainAccountName = keychainAccountName
        self.keychainRepository = keychainRepository
        self.onConfigChanged = onConfigChanged

        let networkService = NetworkService()
        let cacheRepository = CacheRepository()
        self.usageService = usageService ?? UsageService(
            networkService: networkService,
            cacheRepository: cacheRepository,
            keychainRepository: keychainRepository,
            keychainAccountName: keychainAccountName
        )

        let settingsRepository = SettingsRepository()
        self.notificationService = notificationService ?? NotificationService(
            settingsRepository: settingsRepository
        )

        self.notificationService.setupDelegate()
    }

    // MARK: - Lifecycle

    func bootstrap() async {
        guard !isReady else { return }

        // Check if session key exists under keychainAccountName
        var keyExists = await keychainRepository.exists(account: keychainAccountName)

        // Migration fallback: account_1 can use legacy "default" keychain key
        if !keyExists && keychainAccountName == "account_1" {
            keyExists = await keychainRepository.exists(account: "default")
        }

        isSetupComplete = keyExists
        isReady = true

        if isSetupComplete {
            // Ensure config reflects enabled state after migration
            if !config.isEnabled {
                config.isEnabled = true
            }
            await refreshUsage(forceRefresh: true)
            startRefreshLoop()
        }

        startWakeObserver()
        hasLoadedConfig = true
    }

    // MARK: - Usage

    func refreshUsage(forceRefresh: Bool = false) async {
        guard isSetupComplete else {
            usageData = nil
            return
        }
        guard !isRefreshing else { return }

        if usageData == nil {
            isLoading = true
        }
        isRefreshing = true
        errorMessage = nil

        defer {
            isLoading = false
            isRefreshing = false
        }

        do {
            // If cachedOrganizationId is nil, fetch organizations and cache
            if config.cachedOrganizationId == nil {
                let orgs = try await usageService.fetchOrganizations()
                if let firstOrg = orgs.first, let orgUUID = firstOrg.organizationUUID {
                    config.cachedOrganizationId = orgUUID
                }
            }

            let data = try await usageService.fetchUsage(
                forceRefresh: forceRefresh,
                organizationId: config.cachedOrganizationId
            )
            usageData = data

            await notificationService.evaluateThresholds(
                usageData: data,
                hasNotificationsEnabled: config.hasNotificationsEnabled,
                notificationThresholds: config.notificationThresholds
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Session Key

    func loadSessionKey() async -> String? {
        do {
            return try await keychainRepository.retrieve(account: keychainAccountName)
        } catch KeychainError.notFound {
            // Migration fallback for account_1
            if keychainAccountName == "account_1" {
                return try? await keychainRepository.retrieve(account: "default")
            }
            return nil
        } catch {
            return nil
        }
    }

    func validateAndSaveSessionKey(_ rawValue: String) async throws -> Bool {
        let sessionKey = try SessionKey(rawValue)
        let isValid = try await usageService.validateSessionKey(sessionKey)

        guard isValid else {
            return false
        }

        let organizations = try await usageService.fetchOrganizations(sessionKey: sessionKey)
        guard let firstOrg = organizations.first,
              let orgUUID = firstOrg.organizationUUID else {
            throw AppError.organizationNotFound
        }

        try await keychainRepository.save(sessionKey: sessionKey.value, account: keychainAccountName)

        config.cachedOrganizationId = orgUUID
        config.isFirstLaunch = false
        config.isEnabled = true
        isSetupComplete = true

        await refreshUsage(forceRefresh: true)
        startRefreshLoop()

        return true
    }

    func clearSessionKey() async throws {
        try await keychainRepository.delete(account: keychainAccountName)
        config.cachedOrganizationId = nil
        config.isFirstLaunch = true
        config.isEnabled = false
        isSetupComplete = false
        usageData = nil
        errorMessage = nil
        refreshTask?.cancel()
    }

    // MARK: - Notifications

    func requestNotificationPermissionIfNeeded() async {
        let hasPermission = await notificationService.checkNotificationPermissions()
        if !hasPermission {
            _ = try? await notificationService.requestAuthorization()
        }
    }

    func checkNotificationPermissions() async -> Bool {
        await notificationService.checkNotificationPermissions()
    }

    func sendTestNotification() async throws {
        try await notificationService.sendThresholdNotification(
            percentage: 85.0,
            threshold: .warning,
            resetTime: Date().addingTimeInterval(3600)
        )
    }

    // MARK: - Private

    private func handleConfigChange(previous: AccountConfig) {
        if previous.refreshInterval != config.refreshInterval {
            startRefreshLoop()
        }

        if !config.isEnabled {
            stopRefreshLoop()
        }
    }

    private func startRefreshLoop() {
        refreshTask?.cancel()
        guard isSetupComplete && config.isEnabled else { return }

        let interval = Duration.seconds(Int(config.refreshInterval))
        refreshTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                try? await self.refreshClock.sleep(for: interval)
                await self.refreshUsage()
            }
        }
    }

    private func stopRefreshLoop() {
        refreshTask?.cancel()
        refreshTask = nil
    }

    private func startWakeObserver() {
        wakeTask?.cancel()
        wakeTask = Task { [weak self] in
            guard let self else { return }
            for await _ in NSWorkspace.shared.notificationCenter.notifications(named: NSWorkspace.didWakeNotification) {
                await self.refreshUsage(forceRefresh: true)
            }
        }
    }

    // MARK: - Demo Mode

    #if DEBUG
    /// Applies demo state for App Store screenshots.
    /// Skips normal bootstrap and sets state directly.
    func applyDemoState(
        usageData: UsageData?,
        isSetupComplete: Bool,
        errorMessage: String?,
        isLoading: Bool
    ) {
        self.usageData = usageData
        self.isSetupComplete = isSetupComplete
        self.errorMessage = errorMessage
        self.isLoading = isLoading
        self.isReady = true
        self.hasLoadedConfig = true
        // Don't start refresh loop or wake observer in demo mode
    }
    #endif
}
