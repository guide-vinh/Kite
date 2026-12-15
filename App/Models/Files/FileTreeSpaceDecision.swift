import Foundation
import SwiftUI

/// What Space does in the focused Files tree (TREEQL, Finder's model). Pure.
///
/// - The name sheet (Rename…, New File…) is open: nothing here; the field types the space.
/// - A type-select is running (a letter typed in the list less than `Timing.treeTypeSelectWindow` ago): nothing here;
///   the space belongs to the typed name.
/// - The panel shows the tree's file: it closes.
/// - A row is selected: the panel opens on it; a folder too (Finder shows the folder's icon, size and date).
/// - Nothing selected: nothing here.
enum FileTreeSpaceDecision: Equatable {
    case open(URL)
    case close
    /// The tree does not handle the key; it goes on as it would without Quick Look.
    case passThrough

    static func decide(selection: URL?, isShowing: Bool, isRenaming: Bool, isTypeSelecting: Bool) -> Self {
        if isRenaming || isTypeSelecting {
            return .passThrough
        }
        if isShowing {
            return .close
        }
        guard let selection else {
            return .passThrough
        }
        return .open(selection)
    }

    /// Whether a key press in the list starts or continues a type-select: a printable character with no ⌘ or ⌃ (the
    /// list jumps to the row whose name starts with the typed text). Space counts only inside a running type-select.
    static func isTypeSelectKey(_ characters: String, modifiers: EventModifiers) -> Bool {
        guard modifiers.intersection([.command, .control]).isEmpty, let scalar = characters.unicodeScalars.first,
              characters.unicodeScalars.count == 1
        else {
            return false
        }
        let isFunctionKey = functionKeyRange.contains(scalar.value)
        return !isFunctionKey && !CharacterSet.controlCharacters.contains(scalar) && scalar != " "
    }

    /// AppKit's private-use characters for arrow, function and editing keys (`NSUpArrowFunctionKey` …).
    private static let functionKeyRange: ClosedRange<UInt32> = 0xF700 ... 0xF8FF
}
