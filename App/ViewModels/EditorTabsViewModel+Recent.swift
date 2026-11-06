import Foundation

/// Recent Files: the window's open tabs in activation order (most recently used first, `RecentTabOrder`). The order is
/// kept in memory per project window ([design choice] like IntelliJ's switcher it is about this session; restored tabs
/// are listed in strip order until activated). Diff tabs are not files: Recent Files opens a file, never a diff.
extension EditorTabsViewModel {
    /// The open tabs' files for Recent Files: the previous tab first, then the active one, then the others from the
    /// most to the least recently activated; tabs never activated follow in strip order.
    var recentFiles: [URL] {
        let fileTabs = tabs.filter { $0.diff == nil }.map(\.id)
        return RecentTabOrder.recentFiles(
            activation: activationOrder.filter(fileTabs.contains),
            strip: fileTabs,
            active: activeTabID.flatMap { fileTabs.contains($0) ? $0 : nil }
        ).compactMap { tab(withID: $0)?.url }
    }

    /// Moves `id` to the front of the activation order and drops tabs that are no longer open.
    func noteActivation(of id: UUID) {
        let open = activationOrder.filter { tab(withID: $0) != nil }
        activationOrder = RecentTabOrder.noting(id, in: open)
    }
}
