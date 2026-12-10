import SwiftUI

/// The chips of an editor tab band (`EditorTabBarView`): a file or diff tab's `EditorTabButton`, a terminal's
/// `EditorTerminalTabButton` (TERMTAB), each with its menu, including the pane item (SPLIT).
extension EditorTabBarView {
    @ViewBuilder func button(for tab: EditorTab) -> some View {
        if let terminal = tab.terminal {
            terminalButton(for: tab, terminal: terminal)
        } else {
            fileButton(for: tab)
        }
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

    func fileButton(for tab: EditorTab) -> some View {
        let id = tab.id
        return EditorTabButton(
            tab: tab,
            isActive: id == paneActiveTabID,
            help: EditorTabLabel.help(for: tab.displayURL, projectRoot: viewModel.project.url),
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
