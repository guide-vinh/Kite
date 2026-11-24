import SwiftUI

/// Window menu (G3), under Coordinator and Switch Project (`ProjectRailCommands`), since both items act across every
/// open project and window, like those:
/// - **AI Sessions** (⌃⌥⌘S): opens the sessions board's card in the key project window, or closes it; disabled
///   outside a project window.
/// - **Next Session That Needs You** (⌃⌥⌘N): jumps to the next waiting AI session, oldest first, in whatever window
///   it is (`SessionsBoardViewModel.nextNeedingYou()`), its terminal focused. A menu item, so it acts with a terminal
///   focused too (the terminal declines key equivalents). While nothing waits it is disabled and says why in its
///   title: "No Session Needs You" (a visible reason, not a tooltip).
struct SessionsBoardCommands: Commands {
    /// The current keymap (`KeymapSettingsViewModel.keymap`, passed by value so a new preset rebuilds the items).
    let keymap: Keymap
    let board: SessionsBoardViewModel
    @FocusedValue(\.workspace) private var workspace: WorkspaceViewModel?

    var body: some Commands {
        CommandGroup(after: .windowArrangement) {
            Divider()
            Button {
                workspace?.sessionsBoardCard.toggle(rows: board.rows)
            } label: {
                Text(verbatim: ShortcutAction.showSessionsBoard.title())
            }
            .keyboardShortcut(keymap.shortcut(for: .showSessionsBoard))
            .disabled(workspace == nil)
            Button {
                board.nextNeedingYou()
            } label: {
                Text(verbatim: nextTitle)
            }
            .keyboardShortcut(keymap.shortcut(for: .nextSessionNeedingYou))
            .disabled(!board.hasSessionNeedingYou)
        }
    }

    private var nextTitle: String {
        board.hasSessionNeedingYou ? ShortcutAction.nextSessionNeedingYou.title() : SessionsBoardText.noneNeedsYou()
    }
}
