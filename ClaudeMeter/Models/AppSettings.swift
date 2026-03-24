//
//  AppSettings.swift
//  ClaudeMeter
//
//  Created by Edd on 2025-11-14.
//

import Foundation

/// Global application settings (non-per-account)
struct AppSettings: Codable, Equatable, Sendable {
    /// Per-account configurations (always exactly 2)
    var accounts: [AccountConfig]

    /// Whether the global keyboard shortcut is enabled
    var isGlobalHotkeyEnabled: Bool

    /// The configured global keyboard shortcut
    var globalHotkey: GlobalHotkey

    static let `default` = AppSettings(
        accounts: [
            AccountConfig(
                id: UUID(),
                label: "Account 1",
                isEnabled: false,
                refreshInterval: 60,
                hasNotificationsEnabled: true,
                notificationThresholds: .default,
                isSonnetUsageShown: false,
                iconStyle: .battery,
                cachedOrganizationId: nil,
                isFirstLaunch: true
            ),
            AccountConfig(
                id: UUID(),
                label: "Account 2",
                isEnabled: false,
                refreshInterval: 60,
                hasNotificationsEnabled: true,
                notificationThresholds: .default,
                isSonnetUsageShown: false,
                iconStyle: .battery,
                cachedOrganizationId: nil,
                isFirstLaunch: true
            ),
        ],
        isGlobalHotkeyEnabled: false,
        globalHotkey: .default
    )

    enum CodingKeys: String, CodingKey {
        case accounts
        case isGlobalHotkeyEnabled = "global_hotkey_enabled"
        case globalHotkey = "global_hotkey"
    }
}

extension AppSettings {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        accounts = try container.decodeIfPresent([AccountConfig].self, forKey: .accounts) ?? AppSettings.default.accounts
        isGlobalHotkeyEnabled = try container.decodeIfPresent(Bool.self, forKey: .isGlobalHotkeyEnabled) ?? false
        globalHotkey = try container.decodeIfPresent(GlobalHotkey.self, forKey: .globalHotkey) ?? .default
    }
}
