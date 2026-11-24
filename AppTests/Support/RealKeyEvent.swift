import AppKit
import Carbon.HIToolbox
@testable import Kite
import SwiftUI
import Testing

/// Key-down events built the way AppKit builds a typed key: a `CGEvent` for the physical key (never posted; no input
/// reaches any app), converted by `NSEvent(cgEvent:)`, so `characters` / `charactersIgnoringModifiers` come from the
/// keyboard layout. AppKit matches menu key equivalents of shifted keys (⌃⇧=, ⇧⌘O) through that layout data; an
/// `NSEvent.keyEvent(...)` built from strings alone does not match them (measured on macOS 27, round A1 report).
///
/// The key code of a character key is looked up on the current layout (the code whose unmodified key types the
/// character), so the events do not assume a US layout; function keys, arrows, Page Up / Down, Home, End, Tab, Return
/// and Delete have fixed codes, as do Escape and Space.
@MainActor
enum RealKeyEvent {
    private static let fixedKeyCodes: [Character: Int] = [
        KeyEquivalent.upArrow.character: kVK_UpArrow,
        KeyEquivalent.downArrow.character: kVK_DownArrow,
        KeyEquivalent.leftArrow.character: kVK_LeftArrow,
        KeyEquivalent.rightArrow.character: kVK_RightArrow,
        KeyEquivalent.space.character: kVK_Space,
        KeyEquivalent.tab.character: kVK_Tab,
        KeyEquivalent.return.character: kVK_Return,
        KeyEquivalent.delete.character: kVK_Delete,
        KeyEquivalent.escape.character: kVK_Escape,
        KeyEquivalent.pageUp.character: kVK_PageUp,
        KeyEquivalent.pageDown.character: kVK_PageDown,
        KeyEquivalent.home.character: kVK_Home,
        KeyEquivalent.end.character: kVK_End,
        ShortcutRegistry.functionKey6: kVK_F6,
        ShortcutRegistry.functionKey12: kVK_F12,
    ]

    /// The key-down of `shortcut`. A character typed with Shift on the layout (Kite classic's ⌘+ is ⇧⌘= on a US
    /// layout) is pressed with Shift, as on the keyboard.
    static func keyDown(for shortcut: Shortcut) throws -> NSEvent {
        let key = try #require(physicalKey(for: shortcut.key), "no key types \(shortcut.key.debugDescription)")
        let event = try #require(CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(key.code), keyDown: true))
        event.flags = flags(for: shortcut).union(key.needsShift ? .maskShift : [])
        return try #require(NSEvent(cgEvent: event))
    }

    /// The key code typing `key`, without Shift if possible, else with Shift.
    private static func physicalKey(for key: Character) -> (code: Int, needsShift: Bool)? {
        if let code = fixedKeyCodes[key] {
            return (code, false)
        }
        for needsShift in [false, true] {
            if let code = (0 ..< 128).first(where: { types(key, code: $0, shift: needsShift) }) {
                return (code, needsShift)
            }
        }
        return nil
    }

    private static func types(_ key: Character, code: Int, shift: Bool) -> Bool {
        guard let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: true) else {
            return false
        }
        event.flags = shift ? .maskShift : []
        // Modifier keys' codes convert to flags-changed events, which have no characters.
        guard let converted = NSEvent(cgEvent: event), converted.type == .keyDown else {
            return false
        }
        return converted.charactersIgnoringModifiers == String(key)
    }

    /// The modifiers as Core Graphics flags, plus the Fn / numeric-pad flags the hardware sets on function keys and
    /// arrows.
    private static func flags(for shortcut: Shortcut) -> CGEventFlags {
        var flags: CGEventFlags = []
        if shortcut.modifiers.contains(.command) {
            flags.insert(.maskCommand)
        }
        if shortcut.modifiers.contains(.shift) {
            flags.insert(.maskShift)
        }
        if shortcut.modifiers.contains(.option) {
            flags.insert(.maskAlternate)
        }
        if shortcut.modifiers.contains(.control) {
            flags.insert(.maskControl)
        }
        if Shortcut.functionKeyNumber(of: shortcut.key) != nil {
            flags.insert(.maskSecondaryFn)
        }
        let arrows: [KeyEquivalent] = [.upArrow, .downArrow, .leftArrow, .rightArrow]
        if arrows.map(\.character).contains(shortcut.key) {
            flags.formUnion([.maskSecondaryFn, .maskNumericPad])
        }
        // Page Up / Down, Home and End carry the Fn flag, as AppKit reports them from a keyboard (KX-03).
        let navigation: [KeyEquivalent] = [.pageUp, .pageDown, .home, .end]
        if navigation.map(\.character).contains(shortcut.key) {
            flags.insert(.maskSecondaryFn)
        }
        return flags
    }
}
