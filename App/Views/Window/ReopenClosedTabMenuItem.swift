import SwiftUI

/// Reopen Closed Tab in a tab strip's context menu (REOPENTAB, ADR 2026-12-11-reopen-closed-tab): the same command as
/// File > Reopen Closed Tab, for this window's project, disabled while its list is empty. Shows nothing without a
/// project (renders).
struct ReopenClosedTabMenuItem: View {
    @Environment(\.reopenClosedTabWorkspace) private var workspace

    var body: some View {
        if let workspace {
            Button {
                workspace.reopenClosedTab()
            } label: {
                Text("reopenClosedTab.menu.title", tableName: "Workspace")
            }
            .disabled(!workspace.closedTabs.canReopen)
        }
    }
}
