import SwiftUI

/// Shown when every terminal tab was closed; the window stays open. The compact Floating Glass stack (spec §2) with
/// the primary "New Terminal ⌘T" button (the shortcut from `ShortcutRegistry`). In the editor area while the terminals
/// are tabs there (audit 0.1.10 D6, `EditorAreaEmptyState`), also "Show Terminals in Panel".
struct TerminalEmptyStateView: View {
    let canCreateTab: Bool
    let onNewTab: () -> Void
    /// The secondary "Show Terminals in Panel"; `nil`: not offered (the panel's own empty state).
    var onShowInPanel: (@MainActor () -> Void)?

    var body: some View {
        EmptyStateView(
            style: .compact,
            systemImage: SymbolName.terminal,
            title: Text("terminal.empty.title", tableName: "Terminal"),
            message: Text("terminal.empty.message", tableName: "Terminal"),
            primary: LabeledAction(
                title: Text("terminal.empty.newTerminal", tableName: "Terminal"), isEnabled: canCreateTab
            ) {
                onNewTab()
            },
            primaryShortcut: .newTerminalTab,
            action: onShowInPanel.map { show in
                LabeledAction(title: Text("terminal.layout.showInPanel", tableName: "Terminal"), perform: show)
            }
        )
    }
}
