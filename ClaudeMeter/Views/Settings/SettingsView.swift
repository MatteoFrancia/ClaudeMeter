//
//  SettingsView.swift
//  ClaudeMeter
//
//  Created by Edd on 2025-11-14.
//

import SwiftUI
import ServiceManagement
import AppKit

/// Settings view with tabbed interface: two account tabs, General, and About.
struct SettingsView: View {
    @Bindable var appModel: AppModel

    @State private var launchAtLogin: Bool = SMAppService.mainApp.status == .enabled
    @State private var hasAccessibilityPermission: Bool = true

    var body: some View {
        TabView {
            accountTab(for: appModel.accounts[0])
                .tabItem { Label(appModel.accounts[0].config.label, systemImage: "person.circle") }
            accountTab(for: appModel.accounts[1])
                .tabItem { Label(appModel.accounts[1].config.label, systemImage: "person.circle") }
            generalTab
                .tabItem { Label("General", systemImage: "gearshape") }
            aboutTab
                .tabItem { Label("About", systemImage: "info.circle") }
        }
        .frame(width: 500)
        .onAppear {
            hasAccessibilityPermission = appModel.isGlobalHotkeyPermissionGranted
        }
        .onChange(of: launchAtLogin) { _, newValue in
            updateLaunchAtLogin(newValue)
        }
        .onChange(of: appModel.isGlobalHotkeyEnabled) { _, _ in
            hasAccessibilityPermission = appModel.isGlobalHotkeyPermissionGranted
        }
    }

    // MARK: - Account Tab

    private func accountTab(for accountModel: AccountModel) -> some View {
        AccountSettingsView(accountModel: accountModel)
    }

    // MARK: - General Tab

    private var generalTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            launchAtLoginSection
            globalHotkeySection
        }
        .padding(24)
    }

    // MARK: - Launch at Login Section

    private var launchAtLoginSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Start at Login")
                    .font(.subheadline)
                Text("Automatically launch ClaudeMeter when you log in")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Toggle("", isOn: $launchAtLogin)
                .labelsHidden()
        }
        .padding()
        .background(.quaternary.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Global Hotkey Section

    private var globalHotkeySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Global Keyboard Shortcut")
                        .font(.subheadline)
                    Text("Open the menu bar popover from any application")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Toggle("", isOn: $appModel.isGlobalHotkeyEnabled)
                    .labelsHidden()
            }

            if appModel.isGlobalHotkeyEnabled {
                HStack(spacing: 8) {
                    HotkeyRecorderView(hotkey: $appModel.globalHotkey)
                        .frame(width: 140, height: 28)

                    Text("Click to change")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if !hasAccessibilityPermission {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text("Requires Accessibility permission to work")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Button("Open Settings") {
                            openSystemAccessibilitySettings()
                        }
                        .buttonStyle(.link)
                        .font(.caption)
                    }
                }
            }
        }
        .padding()
        .background(.quaternary.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - About Tab

    private var aboutTab: some View {
        VStack(spacing: 24) {
            // App Icon
            if let appIconImage = NSImage(named: "AppIcon") {
                Image(nsImage: appIconImage)
                    .resizable()
                    .frame(width: 128, height: 128)
                    .cornerRadius(22)
                    .shadow(color: .black.opacity(0.2), radius: 10, x: 0, y: 5)
            } else {
                Image(systemName: "chart.bar.fill")
                    .font(.system(size: 80))
                    .foregroundStyle(.blue)
            }

            // App Name & Version
            VStack(spacing: 8) {
                Text("ClaudeMeter")
                    .font(.system(size: 28, weight: .semibold))

                if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String,
                   let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String {
                    Text("Version \(version) (\(build))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            // Copyright
            VStack(spacing: 4) {
                Text("© 2025 Edd Mann | © 2026 Matteo Francia")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text("Monitor your Claude.ai usage limits.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // Project Link
            Link(destination: URL(string: "https://github.com/eddmann/ClaudeMeter")!) {
                HStack {
                    Image(systemName: "link.circle.fill")
                    Text("View Project on GitHub")
                }
                .frame(maxWidth: 280)
                .padding(.vertical, 10)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Actions

    private func updateLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    private func openSystemAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

// MARK: - Account Settings View

/// Per-account settings panel shown in each account tab.
struct AccountSettingsView: View {
    @Bindable var accountModel: AccountModel

    @State private var sessionKey: String = ""
    @State private var isSessionKeyShown: Bool = false
    @State private var isValidatingSessionKey: Bool = false
    @State private var sessionKeyValidationMessage: String?
    @State private var hasSessionKeyValidationSucceeded: Bool = false

    @State private var isSendingTestNotification: Bool = false
    @State private var testNotificationMessage: String?
    @State private var hasTestNotificationSucceeded: Bool = false
    @State private var notificationError: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !accountModel.isReady {
                    VStack {
                        Spacer()
                        ProgressView("Loading settings...")
                            .controlSize(.large)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, minHeight: 200)
                } else {
                    accountLabelSection
                    accountEnableSection
                    sessionKeySection
                    refreshIntervalSection
                    sonnetUsageSection
                    iconStyleSection
                    notificationsSection
                }
            }
            .padding(24)
        }
        .onAppear {
            Task { @MainActor in
                sessionKey = await accountModel.loadSessionKey() ?? ""
                await updateNotificationStatus()
            }
        }
        .onChange(of: accountModel.config.hasNotificationsEnabled) { _, newValue in
            Task {
                if newValue {
                    await accountModel.requestNotificationPermissionIfNeeded()
                }
                await updateNotificationStatus()
            }
        }
    }

    // MARK: - Account Label Section

    private var accountLabelSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Account Label")
                    .font(.subheadline)
                Text("Custom name shown in the menu bar picker")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            TextField("Account name", text: $accountModel.config.label)
                .textFieldStyle(.roundedBorder)
                .frame(width: 160)
        }
        .padding()
        .background(.quaternary.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Account Enable Section

    private var accountEnableSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Enable Account")
                    .font(.subheadline)
                Text("Show this account's icon in the menu bar")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Toggle("", isOn: $accountModel.config.isEnabled)
                .labelsHidden()
        }
        .padding()
        .background(.quaternary.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Session Key Section

    private var sessionKeySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Session Key")
                .font(.subheadline)

            Text("Your Claude.ai session key authenticates API requests. Find this in your browser's cookies.")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack {
                if isSessionKeyShown {
                    TextField("sk-ant-...", text: $sessionKey)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                } else {
                    SecureField("sk-ant-...", text: $sessionKey)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                }

                Button(action: { isSessionKeyShown.toggle() }) {
                    Image(systemName: isSessionKeyShown ? "eye.slash" : "eye")
                }
                .buttonStyle(.borderless)
                .help(isSessionKeyShown ? "Hide session key" : "Show session key")

                if !sessionKey.isEmpty {
                    Button(action: clearSessionKey) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                    .help("Clear session key")
                }
            }

            HStack {
                Button("Validate & Save") {
                    Task {
                        await validateAndSaveSessionKey()
                    }
                }
                .controlSize(.small)
                .disabled(sessionKey.isEmpty || isValidatingSessionKey)

                if isValidatingSessionKey {
                    ProgressView()
                        .controlSize(.small)
                }

                if let message = sessionKeyValidationMessage {
                    Label(
                        message,
                        systemImage: hasSessionKeyValidationSucceeded ? "checkmark.circle.fill" : "xmark.circle.fill"
                    )
                    .font(.caption)
                    .foregroundStyle(hasSessionKeyValidationSucceeded ? .green : .red)
                }

                Spacer()
            }
        }
        .padding()
        .background(.quaternary.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Refresh Interval Section

    private var refreshIntervalSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Refresh Interval")
                    .font(.subheadline)
                Text("How often to check your usage data")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Picker("", selection: $accountModel.config.refreshInterval) {
                Text("1 minute").tag(60.0)
                Text("5 minutes").tag(300.0)
                Text("10 minutes").tag(600.0)
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .frame(width: 120)
        }
        .padding()
        .background(.quaternary.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Sonnet Usage Section

    private var sonnetUsageSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Show Sonnet Usage")
                    .font(.subheadline)
                Text("Display weekly Sonnet usage in the menu bar popover")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Toggle("", isOn: $accountModel.config.isSonnetUsageShown)
                .labelsHidden()
        }
        .padding()
        .background(.quaternary.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Icon Style Section

    private var iconStyleSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Menu Bar Icon Style")
                .font(.subheadline)

            Text("Choose how the usage indicator appears in your menu bar")
                .font(.caption)
                .foregroundStyle(.secondary)

            IconStylePicker(selection: $accountModel.config.iconStyle)
        }
        .padding()
        .background(.quaternary.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Notifications Section

    private var notificationsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            enableNotificationsSection
            thresholdsSection
                .opacity(accountModel.config.hasNotificationsEnabled ? 1 : 0.5)
                .allowsHitTesting(accountModel.config.hasNotificationsEnabled)
            resetNotificationSection
                .opacity(accountModel.config.hasNotificationsEnabled ? 1 : 0.5)
                .allowsHitTesting(accountModel.config.hasNotificationsEnabled)
            testNotificationSection
                .opacity(accountModel.config.hasNotificationsEnabled ? 1 : 0.5)
                .allowsHitTesting(accountModel.config.hasNotificationsEnabled)
        }
    }

    private var enableNotificationsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Enable Notifications")
                        .font(.subheadline)
                    Text("Get notified when session usage thresholds are reached")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Toggle("", isOn: $accountModel.config.hasNotificationsEnabled)
                    .labelsHidden()
            }

            if let error = notificationError {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Button("Open Settings") {
                        openSystemNotificationSettings()
                    }
                    .buttonStyle(.link)
                    .font(.caption)
                }
            }
        }
        .padding()
        .background(.quaternary.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var thresholdsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Warning Threshold")
                        .font(.subheadline)
                    Spacer()
                    Text("\(Int(warningThresholdValue))%")
                        .foregroundStyle(.orange)
                        .font(.subheadline.monospacedDigit())
                }

                Slider(
                    value: warningThresholdBinding,
                    in: Constants.Thresholds.Notification.warningMin...Constants.Thresholds.Notification.warningMax,
                    step: Constants.Thresholds.Notification.step
                )
                .tint(.orange)

                Text("Get notified when session usage reaches this percentage")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()
                .padding(.vertical, 4)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Critical Threshold")
                        .font(.subheadline)
                    Spacer()
                    Text("\(Int(criticalThresholdValue))%")
                        .foregroundStyle(.red)
                        .font(.subheadline.monospacedDigit())
                }

                Slider(
                    value: criticalThresholdBinding,
                    in: Constants.Thresholds.Notification.criticalMin...Constants.Thresholds.Notification.criticalMax,
                    step: Constants.Thresholds.Notification.step
                )
                .tint(.red)

                Text("Get urgent notification when session usage reaches this percentage")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if criticalThresholdValue <= warningThresholdValue {
                    Label("Critical threshold must be higher than warning", systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
        .padding()
        .background(.quaternary.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var resetNotificationSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Notify on Session Reset")
                    .font(.subheadline)
                Text("Get notified when your usage limit resets")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Toggle("", isOn: isNotifiedOnResetBinding)
                .labelsHidden()
        }
        .padding()
        .background(.quaternary.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var testNotificationSection: some View {
        HStack {
            Button("Send Test Notification") {
                Task {
                    await sendTestNotification()
                }
            }
            .controlSize(.small)
            .disabled(isSendingTestNotification)

            if isSendingTestNotification {
                ProgressView()
                    .controlSize(.small)
            }

            if let message = testNotificationMessage {
                Label(
                    message,
                    systemImage: hasTestNotificationSucceeded ? "checkmark.circle.fill" : "xmark.circle.fill"
                )
                .font(.caption)
                .foregroundStyle(hasTestNotificationSucceeded ? .green : .red)
            }

            Spacer()
        }
        .padding()
        .background(.quaternary.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Bindings

    private var warningThresholdBinding: Binding<Double> {
        Binding(
            get: { accountModel.config.notificationThresholds.warningThreshold },
            set: { accountModel.config.notificationThresholds.warningThreshold = $0 }
        )
    }

    private var criticalThresholdBinding: Binding<Double> {
        Binding(
            get: { accountModel.config.notificationThresholds.criticalThreshold },
            set: { accountModel.config.notificationThresholds.criticalThreshold = $0 }
        )
    }

    private var isNotifiedOnResetBinding: Binding<Bool> {
        Binding(
            get: { accountModel.config.notificationThresholds.isNotifiedOnReset },
            set: { accountModel.config.notificationThresholds.isNotifiedOnReset = $0 }
        )
    }

    private var warningThresholdValue: Double {
        accountModel.config.notificationThresholds.warningThreshold
    }

    private var criticalThresholdValue: Double {
        accountModel.config.notificationThresholds.criticalThreshold
    }

    // MARK: - Actions

    @MainActor
    private func updateNotificationStatus() async {
        let hasPermission = await accountModel.checkNotificationPermissions()
        if !hasPermission {
            notificationError = "Notifications disabled in System Settings"
            if accountModel.config.hasNotificationsEnabled {
                accountModel.config.hasNotificationsEnabled = false
            }
        } else {
            notificationError = nil
        }
    }

    @MainActor
    private func validateAndSaveSessionKey() async {
        guard !sessionKey.isEmpty else {
            sessionKeyValidationMessage = "Session key cannot be empty"
            hasSessionKeyValidationSucceeded = false
            return
        }

        isValidatingSessionKey = true
        sessionKeyValidationMessage = nil
        hasSessionKeyValidationSucceeded = false

        do {
            let isValid = try await accountModel.validateAndSaveSessionKey(sessionKey)

            if isValid {
                sessionKeyValidationMessage = "Session key saved"
                hasSessionKeyValidationSucceeded = true

                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(2))
                    sessionKeyValidationMessage = nil
                    hasSessionKeyValidationSucceeded = false
                }
            } else {
                sessionKeyValidationMessage = "Session key validation failed"
                hasSessionKeyValidationSucceeded = false
            }
        } catch let error as SessionKeyError {
            sessionKeyValidationMessage = error.localizedDescription
            hasSessionKeyValidationSucceeded = false
        } catch {
            sessionKeyValidationMessage = "Validation failed: \(error.localizedDescription)"
            hasSessionKeyValidationSucceeded = false
        }

        isValidatingSessionKey = false
    }

    private func clearSessionKey() {
        Task { @MainActor in
            do {
                try await accountModel.clearSessionKey()
                sessionKey = ""
                sessionKeyValidationMessage = nil
                hasSessionKeyValidationSucceeded = false
            } catch {
                sessionKeyValidationMessage = "Failed to clear: \(error.localizedDescription)"
                hasSessionKeyValidationSucceeded = false
            }
        }
    }

    @MainActor
    private func sendTestNotification() async {
        isSendingTestNotification = true
        testNotificationMessage = nil
        hasTestNotificationSucceeded = false

        do {
            let hasPermission = await accountModel.checkNotificationPermissions()
            if !hasPermission {
                await accountModel.requestNotificationPermissionIfNeeded()
                let granted = await accountModel.checkNotificationPermissions()
                if !granted {
                    testNotificationMessage = "Permission denied"
                    hasTestNotificationSucceeded = false
                    isSendingTestNotification = false
                    return
                }
            }

            try await accountModel.sendTestNotification()

            testNotificationMessage = "Test notification sent!"
            hasTestNotificationSucceeded = true

            Task { @MainActor in
                try? await Task.sleep(for: .seconds(2))
                testNotificationMessage = nil
                hasTestNotificationSucceeded = false
            }
        } catch {
            testNotificationMessage = "Failed: \(error.localizedDescription)"
            hasTestNotificationSucceeded = false
        }

        isSendingTestNotification = false
    }

    private func openSystemNotificationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.notifications") {
            NSWorkspace.shared.open(url)
        }
    }
}
