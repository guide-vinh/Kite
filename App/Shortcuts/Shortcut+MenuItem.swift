import AppKit
import SwiftUI

/// A menu item's key equivalent as a `Shortcut` (Search Everywhere shows the keys of every main-menu item, the
/// system's too, as menus draw them).
extension Shortcut {
    /// AppKit's backspace character, which a menu item holds for SwiftUI's `.delete` key.
    private static let menuBackspace: Character = "\u{08}"

    /// `nil` for an item without a key equivalent. An upper-case letter means Shift (AppKit's convention).
    init?(menuKey: String, modifierMask: NSEvent.ModifierFlags) {
        guard menuKey.count == 1, var key = menuKey.first else {
            return nil
        }
        var modifiers = Set(ShortcutModifier.allCases.filter { modifierMask.contains($0.modifierFlag) })
        if key.isLetter, key.isUppercase {
            modifiers.insert(.shift)
            key = Character(key.lowercased())
        }
        if key == Self.menuBackspace {
            key = KeyEquivalent.delete.character
        }
        self.init(key: key, modifiers: modifiers)
    }
}
