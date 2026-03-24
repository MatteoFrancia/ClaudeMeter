//
//  HotkeyService.swift
//  ClaudeMeter
//
//  Created by mfrancia on 2026-03-24.
//

import AppKit
import ApplicationServices

/// Manages a configurable global keyboard shortcut that opens the menu bar popover.
@MainActor
final class HotkeyService {
    private var eventMonitor: Any?

    var hasAccessibilityPermission: Bool {
        AXIsProcessTrusted()
    }

    /// Starts monitoring for the given hotkey combination.
    /// Replaces any previously registered monitor.
    func start(with hotkey: GlobalHotkey) {
        stop()
        promptForAccessibilityIfNeeded()
        let keyCode = hotkey.keyCode
        let modifiers = hotkey.nsModifierFlags
        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { event in
            guard event.keyCode == keyCode,
                  event.modifierFlags.intersection(.deviceIndependentFlagsMask) == modifiers
            else { return }
            Task { @MainActor in
                NotificationCenter.default.post(name: .openUsagePopover, object: nil)
            }
        }
    }

    func stop() {
        guard let monitor = eventMonitor else { return }
        NSEvent.removeMonitor(monitor)
        eventMonitor = nil
    }

    private func promptForAccessibilityIfNeeded() {
        guard !AXIsProcessTrusted() else { return }
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }
}
