//
//  MenuBarManager.swift
//  ClaudeMeter
//
//  Created by Edd on 2026-01-14.
//

import AppKit
import Observation
import SwiftUI

/// Manages NSStatusItems (one per account) and a single shared NSPopover.
@MainActor
final class MenuBarManager {
    private let appModel: AppModel
    private var statusItems: [Int: NSStatusItem] = [:]
    private var popover: NSPopover?
    private let iconRenderer = MenuBarIconRenderer()
    private var iconCaches: [Int: IconCache] = [:]
    private var openUsageObserver: NSObjectProtocol?

    init(appModel: AppModel) {
        self.appModel = appModel
    }

    func start() {
        setupStatusItem(for: 0)
        if appModel.accounts[1].config.isEnabled {
            setupStatusItem(for: 1)
        }
        createPopover()
        observeIconUpdates(for: 0)
        observeIconUpdates(for: 1)
        observeAccountEnabledState()
        observeOpenPopoverRequests()

        Task {
            await appModel.bootstrap()
        }
    }

    #if DEBUG
    /// Starts the menu bar without calling bootstrap.
    /// Used in demo mode when state is pre-configured.
    func startWithoutBootstrap() {
        setupStatusItem(for: 0)
        if appModel.accounts[1].config.isEnabled {
            setupStatusItem(for: 1)
        }
        createPopover()
        observeIconUpdates(for: 0)
        observeIconUpdates(for: 1)
        observeAccountEnabledState()
        observeOpenPopoverRequests()
    }
    #endif

    deinit {
        if let openUsageObserver {
            NotificationCenter.default.removeObserver(openUsageObserver)
        }
    }

    // MARK: - Setup

    private func setupStatusItem(for index: Int) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = item.button else { return }

        button.tag = index
        button.target = self
        button.action = #selector(handleButtonClick(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.imagePosition = .imageOnly
        button.setAccessibilityLabel("ClaudeMeter \(index + 1)")

        statusItems[index] = item
        iconCaches[index] = IconCache()

        updateIcon(for: index)
    }

    private func removeStatusItem(for index: Int) {
        if let item = statusItems[index] {
            NSStatusBar.system.removeStatusItem(item)
            statusItems[index] = nil
        }
    }

    private func createPopover() {
        let popoverView = MenuBarPopoverView(appModel: appModel) { [weak self] in
            self?.closePopover()
        }
        let hostingController = NSHostingController(rootView: popoverView)

        let popover = NSPopover()
        popover.contentViewController = hostingController
        popover.behavior = .transient
        popover.animates = true

        self.popover = popover
    }

    // MARK: - Observation

    private func observeAccountEnabledState() {
        withObservationTracking {
            _ = appModel.accounts[1].config.isEnabled
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let isEnabled = self.appModel.accounts[1].config.isEnabled
                if isEnabled && self.statusItems[1] == nil {
                    self.setupStatusItem(for: 1)
                    self.observeIconUpdates(for: 1)
                } else if !isEnabled && self.statusItems[1] != nil {
                    self.removeStatusItem(for: 1)
                }
                self.observeAccountEnabledState()
            }
        }
    }

    private func observeOpenPopoverRequests() {
        openUsageObserver = NotificationCenter.default.addObserver(
            forName: .openUsagePopover,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.showPopover()
            }
        }
    }

    private func observeIconUpdates(for index: Int) {
        withObservationTracking {
            _ = appModel.accounts[index].usageData
            _ = appModel.accounts[index].isLoading
            _ = appModel.accounts[index].config.iconStyle
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.updateIcon(for: index)
                self.observeIconUpdates(for: index)
            }
        }
    }

    private func updateIcon(for index: Int) {
        guard let button = statusItems[index]?.button else { return }
        guard let cache = iconCaches[index] else { return }

        let account = appModel.accounts[index]
        let percentage = clamped(account.usageData?.sessionUsage.percentage ?? 0)
        let weeklyPercentage = clamped(account.usageData?.weeklyUsage.percentage ?? 0)
        let status = account.usageData?.primaryStatus ?? .safe
        let isStale = account.usageData?.isStale ?? false
        let isLoading = account.isLoading
        let style = account.config.iconStyle

        if let cachedImage = cache.get(
            percentage: percentage,
            status: status,
            isLoading: isLoading,
            isStale: isStale,
            iconStyle: style,
            weeklyPercentage: weeklyPercentage
        ) {
            button.image = cachedImage
            return
        }

        let image = iconRenderer.render(
            percentage: percentage,
            status: status,
            isLoading: isLoading,
            isStale: isStale,
            iconStyle: style,
            weeklyPercentage: weeklyPercentage
        )

        cache.set(
            image,
            percentage: percentage,
            status: status,
            isLoading: isLoading,
            isStale: isStale,
            iconStyle: style,
            weeklyPercentage: weeklyPercentage
        )

        button.image = image
    }

    private func clamped(_ value: Double) -> Double {
        max(0, min(value, 100))
    }

    // MARK: - Popover Control

    @objc private func handleButtonClick(_ sender: NSStatusBarButton) {
        let index = sender.tag
        appModel.selectedAccountIndex = index
        guard let popover else { return }
        popover.isShown ? closePopover() : showPopover(from: index)
    }

    private func showPopover(from index: Int) {
        guard let button = statusItems[index]?.button, let popover else { return }
        guard !popover.isShown else { return }

        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func showPopover() {
        let index = statusItems[appModel.selectedAccountIndex] != nil
            ? appModel.selectedAccountIndex
            : 0
        showPopover(from: index)
    }

    private func closePopover() {
        popover?.performClose(nil)
    }
}
