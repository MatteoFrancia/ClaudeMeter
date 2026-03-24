//
//  SettingsRepositoryTests.swift
//  ClaudeMeterTests
//
//  Created by Edd on 2026-01-09.
//

import XCTest
@testable import ClaudeMeter

final class SettingsRepositoryTests: XCTestCase {
    func test_settingsPersistAcrossLaunches() async throws {
        let suiteName = "SettingsRepositoryTests.\(UUID().uuidString)"
        let userDefaults = UserDefaults(suiteName: suiteName)
        defer { userDefaults?.removePersistentDomain(forName: suiteName) }

        let repository = SettingsRepository(userDefaults: userDefaults ?? .standard)
        var settings = AppSettings.default

        // Mutate global settings
        settings.isGlobalHotkeyEnabled = true

        // Mutate per-account settings
        settings.accounts[0].refreshInterval = 300
        settings.accounts[0].hasNotificationsEnabled = false
        settings.accounts[0].isFirstLaunch = false
        settings.accounts[0].cachedOrganizationId = UUID(uuidString: TestConstants.organizationUUIDString)
        settings.accounts[0].iconStyle = .segments

        try await repository.save(settings)
        let loaded = await repository.load()

        XCTAssertEqual(loaded.isGlobalHotkeyEnabled, settings.isGlobalHotkeyEnabled)
        XCTAssertEqual(loaded.accounts[0].refreshInterval, settings.accounts[0].refreshInterval)
        XCTAssertEqual(loaded.accounts[0].hasNotificationsEnabled, settings.accounts[0].hasNotificationsEnabled)
        XCTAssertEqual(loaded.accounts[0].isFirstLaunch, settings.accounts[0].isFirstLaunch)
        XCTAssertEqual(loaded.accounts[0].cachedOrganizationId, settings.accounts[0].cachedOrganizationId)
        XCTAssertEqual(loaded.accounts[0].iconStyle, settings.accounts[0].iconStyle)
    }

    func test_notificationStatePersistsAcrossLaunches() async throws {
        let suiteName = "SettingsRepositoryTests.\(UUID().uuidString)"
        let userDefaults = UserDefaults(suiteName: suiteName)
        defer { userDefaults?.removePersistentDomain(forName: suiteName) }

        let repository = SettingsRepository(userDefaults: userDefaults ?? .standard)
        var state = NotificationState()
        state.hasWarningBeenNotified = true
        state.hasCriticalBeenNotified = true
        state.lastPercentage = 85

        try await repository.saveNotificationState(state)
        let loaded = await repository.loadNotificationState()

        XCTAssertEqual(loaded, state)
    }
}
