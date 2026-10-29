import SwiftUI

/// Hands the key window's terminal panel to the menu commands (`TerminalCommands`).
struct TerminalTabsFocusedValueKey: FocusedValueKey {
    typealias Value = TerminalTabsViewModel
}

extension FocusedValues {
    /// The terminal panel of the key window's workspace; `nil` when no workspace is open.
    var terminalTabs: TerminalTabsViewModel? {
        get { self[TerminalTabsFocusedValueKey.self] }
        set { self[TerminalTabsFocusedValueKey.self] = newValue }
    }
}
