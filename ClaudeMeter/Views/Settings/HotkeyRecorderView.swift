//
//  HotkeyRecorderView.swift
//  ClaudeMeter
//
//  Created by mfrancia on 2026-03-24.
//

import AppKit
import SwiftUI

/// A SwiftUI wrapper around the AppKit key-recorder control.
struct HotkeyRecorderView: NSViewRepresentable {
    @Binding var hotkey: GlobalHotkey

    func makeNSView(context: Context) -> HotkeyRecorderNSView {
        let view = HotkeyRecorderNSView()
        view.onHotkeyRecorded = { newHotkey in
            hotkey = newHotkey
        }
        view.currentHotkey = hotkey
        return view
    }

    func updateNSView(_ nsView: HotkeyRecorderNSView, context: Context) {
        nsView.currentHotkey = hotkey
    }
}

// MARK: - AppKit Control

final class HotkeyRecorderNSView: NSView {

    var currentHotkey: GlobalHotkey? {
        didSet { needsDisplay = true }
    }
    var onHotkeyRecorded: ((GlobalHotkey) -> Void)?

    private var isRecording = false {
        didSet { needsDisplay = true }
    }

    override var acceptsFirstResponder: Bool { true }
    override var isFlipped: Bool { true }
    override var intrinsicContentSize: NSSize { NSSize(width: 140, height: 28) }

    // MARK: - Mouse

    override func mouseDown(with event: NSEvent) {
        isRecording ? stopRecording() : startRecording()
    }

    // MARK: - Keyboard

    override func keyDown(with event: NSEvent) {
        guard isRecording else { super.keyDown(with: event); return }

        // Escape cancels recording
        if event.keyCode == 53 { stopRecording(); return }

        // Ignore bare modifier-only key presses (keyCode 54-63 range etc.)
        if isModifierOnlyKeyCode(event.keyCode) { return }

        if let hotkey = GlobalHotkey.from(event: event) {
            onHotkeyRecorded?(hotkey)
            stopRecording()
        }
    }

    override func resignFirstResponder() -> Bool {
        isRecording = false
        return super.resignFirstResponder()
    }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        let rect = bounds.insetBy(dx: 1, dy: 1)
        let path = NSBezierPath(roundedRect: rect, xRadius: 6, yRadius: 6)

        if isRecording {
            NSColor.controlAccentColor.withAlphaComponent(0.12).setFill()
        } else {
            NSColor.controlBackgroundColor.setFill()
        }
        path.fill()

        if isRecording {
            NSColor.controlAccentColor.setStroke()
            path.lineWidth = 2
        } else {
            NSColor.separatorColor.setStroke()
            path.lineWidth = 1
        }
        path.stroke()

        let text: String
        let color: NSColor
        if isRecording {
            text = "Type shortcut…"
            color = NSColor.secondaryLabelColor
        } else {
            text = currentHotkey?.displayString ?? "Click to set"
            color = NSColor.labelColor
        }

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 13, weight: .medium),
            .foregroundColor: color,
        ]
        let str = NSAttributedString(string: text, attributes: attrs)
        let size = str.size()
        let origin = CGPoint(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2)
        str.draw(at: origin)
    }

    // MARK: - Private

    private func startRecording() {
        isRecording = true
        window?.makeFirstResponder(self)
    }

    private func stopRecording() {
        isRecording = false
        window?.makeFirstResponder(nil)
    }

    /// Returns true for virtual key codes that are modifier keys themselves.
    private func isModifierOnlyKeyCode(_ keyCode: UInt16) -> Bool {
        // Shift, Control, Option, Command, Caps Lock, Fn
        let modifierKeyCodes: Set<UInt16> = [54, 55, 56, 57, 58, 59, 60, 61, 62, 63]
        return modifierKeyCodes.contains(keyCode)
    }
}
