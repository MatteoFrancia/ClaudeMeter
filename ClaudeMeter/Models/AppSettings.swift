//
//  AppSettings.swift
//  ClaudeMeter
//
//  Created by Edd on 2025-11-14.
//

import Foundation

/// User preferences and app configuration
struct AppSettings: Codable, Equatable, Sendable {
    /// Refresh interval in seconds (60-600)
    var refreshInterval: TimeInterval

    /// Whether notifications are enabled
    var hasNotificationsEnabled: Bool

    /// Notification thresholds
    var notificationThresholds: NotificationThresholds

    /// Whether this is first launch
    var isFirstLaunch: Bool

    /// Last known organization ID (cached)
    var cachedOrganizationId: UUID?

    /// Whether to show Sonnet usage in the popover
    var isSonnetUsageShown: Bool

    /// Menu bar icon display style
    var iconStyle: IconStyle

    /// Whether the global keyboard shortcut is enabled
    var isGlobalHotkeyEnabled: Bool

    /// The configured global keyboard shortcut
    var globalHotkey: GlobalHotkey

    static let `default` = AppSettings(
        refreshInterval: 60,
        hasNotificationsEnabled: true,
        notificationThresholds: .default,
        isFirstLaunch: true,
        cachedOrganizationId: nil,
        isSonnetUsageShown: false,
        iconStyle: .battery,
        isGlobalHotkeyEnabled: false,
        globalHotkey: .default
    )

    enum CodingKeys: String, CodingKey {
        case refreshInterval = "refresh_interval"
        case hasNotificationsEnabled = "notifications_enabled"
        case notificationThresholds = "notification_thresholds"
        case isFirstLaunch = "is_first_launch"
        case cachedOrganizationId = "cached_organization_id"
        case isSonnetUsageShown = "show_sonnet_usage"
        case iconStyle = "icon_style"
        case isGlobalHotkeyEnabled = "global_hotkey_enabled"
        case globalHotkey = "global_hotkey"
    }
}

extension AppSettings {
    /// Validate refresh interval is within bounds
    mutating func setRefreshInterval(_ interval: TimeInterval) {
        refreshInterval = max(60, min(600, interval))
    }
}

extension AppSettings {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        refreshInterval = try container.decode(TimeInterval.self, forKey: .refreshInterval)
        hasNotificationsEnabled = try container.decode(Bool.self, forKey: .hasNotificationsEnabled)
        notificationThresholds = try container.decode(NotificationThresholds.self, forKey: .notificationThresholds)
        isFirstLaunch = try container.decode(Bool.self, forKey: .isFirstLaunch)
        cachedOrganizationId = try container.decodeIfPresent(UUID.self, forKey: .cachedOrganizationId)
        isSonnetUsageShown = try container.decode(Bool.self, forKey: .isSonnetUsageShown)
        iconStyle = try container.decode(IconStyle.self, forKey: .iconStyle)
        isGlobalHotkeyEnabled = try container.decodeIfPresent(Bool.self, forKey: .isGlobalHotkeyEnabled) ?? false
        globalHotkey = try container.decodeIfPresent(GlobalHotkey.self, forKey: .globalHotkey) ?? .default
    }
}
