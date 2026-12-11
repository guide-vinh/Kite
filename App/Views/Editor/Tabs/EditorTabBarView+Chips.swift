import SwiftUI

/// The chips of an editor tab band (`EditorTabBarView`): a file or diff tab's `EditorTabButton`, a terminal's
/// `EditorTerminalTabButton` (TERMTAB), each with its menu, including the pane item (SPLIT).
extension EditorTabBarView {
    @ViewBuilder func button(for tab: EditorTab, folderHints: [URL: String]) -> some View {
        if let terminal = tab.terminal {
            terminalButton(for: tab, terminal: terminal)
        } else {
            fileButton(for: tab, folderHint: folderHints[tab.displayURL])
        }
    }

    /// The folder hints of the window's file, diff and image tabs whose names repeat (both panes; terminals and
    /// images without a file have no path), keyed by `EditorTab.displayURL`.
    var folderHints: [URL: String] {
        let named = tabs.tabs.filter { $0.terminal == nil && $0.fileName == $0.displayURL.lastPathComponent }
        return EditorTabFolderHint.hints(for: named.map(\.displayURL))
    }

    /// TERMTAB: a terminal's chip, its actions those of the terminal panel's pill.
    func terminalButton(for tab: EditorTab, terminal: TerminalTab) -> some View {
        let panel = viewModel.terminal
        let id = terminal.id
        return EditorTerminalTabButton(
            tab: terminal,
            isActive: tab.id == paneActiveTabID,
            agent: panel.agentKind(ofTab: id),
            isRenaming: panel.renamingTabID == id,
            showsSecureInput: panel.showsSecureInput(tabID: id),
            sendToCoordinator: hubHandoff?.menuEntry(
                for: TerminalNotificationTarget(project: panel.projectRoot, tab: id),
                bundle: LocalizedBundle.bundle(for: locale), locale: locale
            ),
            chipNamespace: chipNamespace,
            actions: EditorTerminalTabActions(
                select: { Task { await tabs.selectFromStrip(tab.id) } },
                close: { panel.requestCloseTab(id: id) },
                beginRename: { panel.beginRename(id: id) },
                commitRename: { name in
                    panel.commitRename(id: id, name: name)
                    widthFreeze.renamed(tab.id, order: paneTabs.map(\.id)) // The chip shows its new name.
                },
                cancelRename: { panel.cancelRename(id: id) },
                moveToPanel: { viewModel.showTerminalsInPanel() }, // Every terminal (ADR 2026-12-04).
                paneMove: viewModel.editorTabPaneMove(for: tab.id),
                moveToOtherPane: { viewModel.moveEditorTabToOtherPane(tab.id) }
            )
        )
    }

    func fileButton(for tab: EditorTab, folderHint: String?) -> some View {
        let id = tab.id
        return EditorTabButton(
            tab: tab,
            isActive: id == paneActiveTabID,
            help: EditorTabLabel.help(for: tab.displayURL, projectRoot: viewModel.project.url),
            folderHint: folderHint,
            chipNamespace: chipNamespace,
            menu: viewModel.editorTabMenu(for: tab)
        ) {
            Task { await tabs.selectFromStrip(id) }
        } onKeepOpen: {
            tabs.keepOpen(id)
        } onClose: {
            Task { await tabs.close(id) }
        } perform: { action in
            viewModel.perform(action, from: viewModel.editorTabMenu(for: tab))
        }
    }
}
