//
//  AccountConfig.swift
//  ClaudeMeter
//
//  Created by Edd on 2026-03-24.
//

import Foundation

/// Per-account configuration
struct AccountConfig: Codable, Equatable, Sendable {
    var id: UUID
    var label: String
    var isEnabled: Bool
    var refreshInterval: TimeInterval
    var hasNotificationsEnabled: Bool
    var notificationThresholds: NotificationThresholds
    var isSonnetUsageShown: Bool
    var iconStyle: IconStyle
    var cachedOrganizationId: UUID?
    var isFirstLaunch: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case label
        case isEnabled = "is_enabled"
        case refreshInterval = "refresh_interval"
        case hasNotificationsEnabled = "notifications_enabled"
        case notificationThresholds = "notification_thresholds"
        case isSonnetUsageShown = "show_sonnet_usage"
        case iconStyle = "icon_style"
        case cachedOrganizationId = "cached_organization_id"
        case isFirstLaunch = "is_first_launch"
    }

    static func makeDefault(label: String) -> AccountConfig {
        AccountConfig(
            id: UUID(),
            label: label,
            isEnabled: false,
            refreshInterval: 60,
            hasNotificationsEnabled: true,
            notificationThresholds: .default,
            isSonnetUsageShown: false,
            iconStyle: .battery,
            cachedOrganizationId: nil,
            isFirstLaunch: true
        )
    }
}

extension AccountConfig {
    mutating func setRefreshInterval(_ interval: TimeInterval) {
        refreshInterval = max(60, min(600, interval))
    }
}

extension AccountConfig {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        label = try container.decodeIfPresent(String.self, forKey: .label) ?? "Account"
        isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
        refreshInterval = try container.decodeIfPresent(TimeInterval.self, forKey: .refreshInterval) ?? 60
        hasNotificationsEnabled = try container.decodeIfPresent(Bool.self, forKey: .hasNotificationsEnabled) ?? true
        notificationThresholds = try container.decodeIfPresent(NotificationThresholds.self, forKey: .notificationThresholds) ?? .default
        isSonnetUsageShown = try container.decodeIfPresent(Bool.self, forKey: .isSonnetUsageShown) ?? false
        iconStyle = try container.decodeIfPresent(IconStyle.self, forKey: .iconStyle) ?? .battery
        cachedOrganizationId = try container.decodeIfPresent(UUID.self, forKey: .cachedOrganizationId)
        isFirstLaunch = try container.decodeIfPresent(Bool.self, forKey: .isFirstLaunch) ?? true
    }
}
