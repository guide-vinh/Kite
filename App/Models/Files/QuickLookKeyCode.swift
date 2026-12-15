import AppKit
import CoreKit

/// The physical keys the Quick Look panel hands to the source it follows (`QuickLookPanelPresenter`), by key code so
/// any keyboard layout or input method (Vietnamese Telex) gives the same key. Pure.
enum QuickLookKeyCode {
    /// `kVK_Space`.
    static let space: UInt16 = 49
    /// `kVK_DownArrow`.
    static let downArrow: UInt16 = 125
    /// `kVK_UpArrow`.
    static let upArrow: UInt16 = 126
    /// Modifiers that make the press another command (⌘↓ and the like stay the panel's or the menu's).
    private static let commandModifiers: NSEvent.ModifierFlags = [.command, .option, .control, .shift]

    /// The follower's key for a key-down of `keyCode` with `modifiers`, or `nil` when it is not one of them.
    static func key(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> QuickLookKey? {
        guard modifiers.intersection(commandModifiers).isEmpty else {
            return nil
        }
        switch keyCode {
        case space: return .toggle
        case downArrow: return .next
        case upArrow: return .previous
        default: return nil
        }
    }
}
