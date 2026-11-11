import Foundation

/// Read-only state of the panel derived from its tabs, the environment and the focus.
extension TerminalTabsViewModel {
    var isLoading: Bool {
        environment == nil
    }

    /// New tabs can be opened once the environment is ready and the workspace is open.
    var canCreateTab: Bool {
        environment != nil && !isClosed
    }

    var selectedTab: TerminalTab? {
        tabs.first { $0.id == selectedTabID }
    }

    /// `true` while keyboard focus is inside one of this panel's terminal views.
    var isTerminalFocused: Bool {
        guard let focusedTabID else {
            return false
        }
        return tabs.contains { $0.id == focusedTabID }
    }
}
