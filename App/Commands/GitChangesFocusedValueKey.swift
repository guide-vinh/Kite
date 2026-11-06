import SwiftUI

/// Hands the Changes panel to the Git menu (`GitCommands`), published ONLY while the Changes list has focus.
struct GitChangesFocusedValueKey: FocusedValueKey {
    typealias Value = GitChangesViewModel
}

extension FocusedValues {
    /// The Changes panel of the key window's workspace while its list has focus; `nil` otherwise.
    var gitChanges: GitChangesViewModel? {
        get { self[GitChangesFocusedValueKey.self] }
        set { self[GitChangesFocusedValueKey.self] = newValue }
    }
}
