//
//  AppModel.swift
//  ClaudeMeter
//
//  Created by Edd on 2026-01-09.
//

import AppKit
import Foundation
import Observation

/// Coordinator model that owns two AccountModel instances and global settings.
@MainActor
@Observable
final class AppModel {
    // MARK: - Published State

    var accounts: [AccountModel]  // always 2 elements

    var isGlobalHotkeyEnabled: Bool = false {
        didSet {
            guard hasLoadedSettings else { return }
            updateHotkeyService()
        }
    }

    var globalHotkey: GlobalHotkey = .default {
        didSet {
            guard hasLoadedSettings else { return }
            updateHotkeyService()
        }
    }

    var selectedAccountIndex: Int = 0

    // MARK: - Dependencies

    @ObservationIgnored private let settingsRepository: SettingsRepositoryProtocol
    @ObservationIgnored private let hotkeyService = HotkeyService()

    // MARK: - Private

    @ObservationIgnored private var settingsSaveTask: Task<Void, Never>?
    @ObservationIgnored private var hasLoadedSettings: Bool = false

    var isGlobalHotkeyPermissionGranted: Bool {
        hotkeyService.hasAccessibilityPermission
    }

    // MARK: - Initialization

    init(
        settingsRepository: SettingsRepositoryProtocol = SettingsRepository(),
        keychainRepository: KeychainRepositoryProtocol? = nil,
        usageService: UsageServiceProtocol? = nil,
        notificationService: NotificationServiceProtocol? = nil
    ) {
        self.settingsRepository = settingsRepository
        let defaultSettings = AppSettings.default

        // Placeholder accounts — will be replaced in wireAccounts after self is available
        self.accounts = [
            AccountModel(config: defaultSettings.accounts[0], keychainAccountName: "account_1"),
            AccountModel(config: defaultSettings.accounts[1], keychainAccountName: "account_2"),
        ]

        // Wire proper accounts with self-referencing callbacks in a deferred task
        let kr = keychainRepository
        let us = usageService
        let ns = notificationService
        Task { @MainActor [weak self] in
            guard let self else { return }
            let c0 = self.accounts[0].config
            let c1 = self.accounts[1].config
            self.accounts[0] = AccountModel(
                config: c0,
                keychainAccountName: "account_1",
                keychainRepository: kr ?? KeychainRepository(),
                usageService: us,
                notificationService: ns,
                onConfigChanged: { [weak self] in self?.scheduleSettingsSave() }
            )
            self.accounts[1] = AccountModel(
                config: c1,
                keychainAccountName: "account_2",
                keychainRepository: kr ?? KeychainRepository(),
                usageService: us,
                notificationService: ns,
                onConfigChanged: { [weak self] in self?.scheduleSettingsSave() }
            )
        }
    }

    // MARK: - Lifecycle

    func bootstrap() async {
        let loadedSettings = await settingsRepository.load()

        // Apply loaded configs to accounts
        if loadedSettings.accounts.count >= 2 {
            accounts[0].config = loadedSettings.accounts[0]
            accounts[1].config = loadedSettings.accounts[1]
        } else if loadedSettings.accounts.count == 1 {
            accounts[0].config = loadedSettings.accounts[0]
        }

        isGlobalHotkeyEnabled = loadedSettings.isGlobalHotkeyEnabled
        globalHotkey = loadedSettings.globalHotkey
        hasLoadedSettings = true

        if isGlobalHotkeyEnabled {
            hotkeyService.start(with: globalHotkey)
        }

        // Bootstrap both accounts concurrently
        async let bootstrap0: Void = accounts[0].bootstrap()
        async let bootstrap1: Void = accounts[1].bootstrap()
        _ = await (bootstrap0, bootstrap1)
    }

    // MARK: - Settings Save

    func scheduleSettingsSave() {
        settingsSaveTask?.cancel()
        settingsSaveTask = Task { [weak self] in
            guard let self else { return }
            try? await self.settingsRepository.save(self.currentSettings)
        }
    }

    var currentSettings: AppSettings {
        AppSettings(
            accounts: [accounts[0].config, accounts[1].config],
            isGlobalHotkeyEnabled: isGlobalHotkeyEnabled,
            globalHotkey: globalHotkey
        )
    }

    // MARK: - Hotkey

    private func updateHotkeyService() {
        if isGlobalHotkeyEnabled {
            hotkeyService.start(with: globalHotkey)
        } else {
            hotkeyService.stop()
        }
        scheduleSettingsSave()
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
        accounts[0].applyDemoState(
            usageData: usageData,
            isSetupComplete: isSetupComplete,
            errorMessage: errorMessage,
            isLoading: isLoading
        )
        hasLoadedSettings = true
    }
    #endif
}
