import SwiftUI

/// The outline keys of the Files tree (FIXBASICS), fixed in every preset as in Finder and every `NSOutlineView`: →
/// opens the selected folder, ← closes it, or on a file or a closed folder selects the folder it is in.
extension ShortcutRegistry {
    static let expandTreeRow = Shortcut(key: KeyEquivalent.rightArrow.character, modifiers: [])
    static let collapseTreeRow = Shortcut(key: KeyEquivalent.leftArrow.character, modifiers: [])
}
