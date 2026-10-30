import SwiftUI

/// Hands the file actions to the menu commands (`FileCommands`), published ONLY while the file tree list has focus.
struct FileTreeActionsFocusedValueKey: FocusedValueKey {
    typealias Value = FileTreeActionsViewModel
}

extension FocusedValues {
    /// The file actions of the key window's workspace while its file tree has focus; `nil` otherwise.
    var fileTreeActions: FileTreeActionsViewModel? {
        get { self[FileTreeActionsFocusedValueKey.self] }
        set { self[FileTreeActionsFocusedValueKey.self] = newValue }
    }
}
