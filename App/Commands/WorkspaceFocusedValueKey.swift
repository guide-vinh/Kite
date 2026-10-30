import SwiftUI

/// Hands the key window's workspace to the menu commands (`ProjectCommands` routes open errors to its banner).
struct WorkspaceFocusedValueKey: FocusedValueKey {
    typealias Value = WorkspaceViewModel
}

extension FocusedValues {
    /// The workspace of the key project window; `nil` when the Welcome window (or no window) is key.
    var workspace: WorkspaceViewModel? {
        get { self[WorkspaceFocusedValueKey.self] }
        set { self[WorkspaceFocusedValueKey.self] = newValue }
    }
}
