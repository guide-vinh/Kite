import SwiftUI

/// Shown when every terminal tab was closed; the window stays open. The compact Floating Glass stack (spec §2) with
/// the primary "New Terminal ⌘T" button (the shortcut from `ShortcutRegistry`).
struct TerminalEmptyStateView: View {
    let canCreateTab: Bool
    let onNewTab: () -> Void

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
            primaryShortcut: .newTerminalTab
        )
    }
}
