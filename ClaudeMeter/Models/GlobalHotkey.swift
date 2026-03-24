//
//  GlobalHotkey.swift
//  ClaudeMeter
//
//  Created by mfrancia on 2026-03-24.
//

import AppKit

/// A global keyboard shortcut defined by a key code and modifier flags.
struct GlobalHotkey: Codable, Equatable, Sendable {
    let keyCode: UInt16
    let modifierFlags: UInt  // NSEvent.ModifierFlags rawValue
    let displayCharacter: String  // pre-computed display label for the key

    var nsModifierFlags: NSEvent.ModifierFlags {
        NSEvent.ModifierFlags(rawValue: modifierFlags)
    }

    /// Full display string, e.g. "⌥⌘C"
    var displayString: String {
        modifierSymbols + displayCharacter
    }

    var modifierSymbols: String {
        var s = ""
        let flags = nsModifierFlags
        if flags.contains(.control) { s += "⌃" }
        if flags.contains(.option)  { s += "⌥" }
        if flags.contains(.shift)   { s += "⇧" }
        if flags.contains(.command) { s += "⌘" }
        return s
    }

    /// Default shortcut: ⌥⌘C
    static let `default` = GlobalHotkey(
        keyCode: 8,
        modifierFlags: NSEvent.ModifierFlags([.command, .option]).rawValue,
        displayCharacter: "C"
    )

    /// Attempts to build a GlobalHotkey from a key-down NSEvent.
    /// Returns nil if the combination lacks a required modifier (⌘ or ⌃).
    static func from(event: NSEvent) -> GlobalHotkey? {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard modifiers.contains(.command) || modifiers.contains(.control) else { return nil }
        let char = keyLabel(for: event)
        return GlobalHotkey(keyCode: event.keyCode, modifierFlags: modifiers.rawValue, displayCharacter: char)
    }

    // MARK: - Private

    private static let specialKeys: [UInt16: String] = [
        36: "↩",    // Return
        48: "⇥",    // Tab
        49: "Space",
        51: "⌫",    // Delete
        117: "⌦",   // Forward Delete
        53: "⎋",    // Escape
        123: "←", 124: "→", 125: "↓", 126: "↑",
        116: "⇞",   // Page Up
        121: "⇟",   // Page Down
        115: "↖",   // Home
        119: "↘",   // End
        122: "F1", 120: "F2",  99: "F3", 118: "F4",
         96: "F5",  97: "F6",  98: "F7", 100: "F8",
        101: "F9", 109: "F10", 103: "F11", 111: "F12",
    ]

    private static func keyLabel(for event: NSEvent) -> String {
        if let special = specialKeys[event.keyCode] { return special }
        return event.charactersIgnoringModifiers?.uppercased() ?? "?"
    }
}
