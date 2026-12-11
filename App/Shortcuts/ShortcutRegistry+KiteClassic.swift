import SwiftUI

/// The "Kite classic" preset: Kite's shortcuts before keymap presets (Xcode / VS Code style), unchanged for every
/// existing action. New actions use Xcode's or VS Code's key where one exists.
extension ShortcutRegistry {
    static func kiteClassicShortcut(for action: ShortcutAction) -> Shortcut? {
        switch action {
        case .openFolder, .openFile, .newTerminalTab, .newAISession, .resumeAISession, .resumeAllAISessions,
             .sendToCoordinator, .newAISessionInWorktree, .showCommandHistory, .closeTerminalTab, .reopenClosedTab,
             .renameItem, .moveToTrash, .moveToTrashAlternate, .save:
            kiteClassicFileShortcut(for: action)
        case .find, .replace, .findNext, .findPrevious, .useSelectionForFind, .recentFiles, .goToLine, .selectNextTab,
             .selectPreviousTab, .selectNextTabAlternate, .selectPreviousTabAlternate, .quickOpen, .findInFiles,
             .findAction:
            kiteClassicFindShortcut(for: action)
        case .showFilesToolWindow, .showChangesToolWindow, .showChangesToolWindowAlternate, .showRunToolWindow,
             .showSearchToolWindow, .showTerminalToolWindow, .toggleMaximizeTerminal:
            kiteClassicToolWindowShortcut(for: action)
        case .jumpToPreviousPrompt, .jumpToNextPrompt, .jumpToPreviousAgentTurn, .jumpToNextAgentTurn,
             .scrollbackPageUp, .scrollbackPageDown, .scrollbackTop, .scrollbackBottom, .clearTerminal, .copyClean,
             .openLastTerminalImage, .toggleChat, .moveTerminalTab, .splitEditorTab, .focusLeftEditorPane,
             .focusRightEditorPane:
            kiteClassicTerminalShortcut(for: action)
        case .codeFontBigger, .codeFontBiggerAlternate, .codeFontSmaller, .codeFontActualSize, .markdownPreview,
             .deleteLine, .toggleLineComment, .duplicateLine, .moveLineUp, .moveLineDown, .selectNextOccurrence,
             .foldRegion, .unfoldRegion, .foldAll, .unfoldAll:
            kiteClassicEditorShortcut(for: action)
        case .branches, .stageAll, .unstageAll, .commit, .nextDiffHunk, .previousDiffHunk, .stageHunk, .discardHunk,
             .reviewSessionChanges:
            kiteClassicGitShortcut(for: action)
        case .openCoordinator, .toggleCoordinatorDashboard, .showSessionsBoard, .nextSessionNeedingYou, .switchProject,
             .nextProject, .previousProject, .goToProject1, .goToProject2, .goToProject3, .goToProject4, .goToProject5,
             .goToProject6, .goToProject7, .goToProject8, .goToProject9:
            kiteClassicWindowShortcut(for: action)
        }
    }

    /// File menu keys: folders, files, terminal tabs, AI sessions, rename, trash, save; `nil` otherwise.
    private static func kiteClassicFileShortcut(for action: ShortcutAction) -> Shortcut? {
        switch action {
        case .openFolder: openFolder
        case .openFile: openFile
        case .newTerminalTab: newTerminalTab
        case .newAISession: newAISession
        // ⌃⌥⌘T, File > Resume AI Session… (G4), the same in both presets.
        case .resumeAISession: resumeAISession
        // ⌃⌥⇧⌘T, File > Resume All AI Sessions (AUTORESUME), the same in both presets.
        case .resumeAllAISessions: resumeAllAISessions
        // ⌃⌥⌘H, File > Send to Coordinator… (G9), the same in both presets.
        case .sendToCoordinator: sendToCoordinator
        // ⌃⇧⌘T, File > New AI Session in New Worktree… (G5), the same in both presets.
        case .newAISessionInWorktree: newAISessionInWorktree
        case .showCommandHistory: showCommandHistory
        case .closeTerminalTab: closeTerminalTab
        case .reopenClosedTab: reopenClosedTab // REOPENTAB, the same in both presets.
        // Return, as in Finder; local to the focused tree list (`onKeyPress`), never a menu key equivalent.
        case .renameItem: Shortcut(key: KeyEquivalent.return.character, modifiers: [])
        case .moveToTrash: moveToTrash
        case .moveToTrashAlternate: nil
        case .save: save
        default: nil
        }
    }

    /// Find and navigate keys: find, replace, recent files, tabs, Go to File, Find Action; `nil` otherwise.
    private static func kiteClassicFindShortcut(for action: ShortcutAction) -> Shortcut? {
        switch action {
        case .find: find
        // ⌥⌘F, Xcode's Find and Replace [design choice].
        case .replace: Shortcut(key: "f", modifiers: [.option, .command])
        case .findNext: findNext
        case .findPrevious: findPrevious
        // ⌘E: the system Use Selection for Find shortcut (`EditorCommands`).
        case .useSelectionForFind: Shortcut(key: "e", modifiers: [.command])
        // Unbound (⌘E is taken): reachable from the menu and Search Everywhere [design choice].
        case .recentFiles: nil
        case .goToLine: goToLine
        case .selectNextTab: selectNextTab
        case .selectPreviousTab: selectPreviousTab
        case .selectNextTabAlternate: selectNextTabAlternate
        case .selectPreviousTabAlternate: selectPreviousTabAlternate
        // ⌘P, as in Xcode / VS Code. SwiftUI's File menu has Print… on ⌘P; Kite prints nothing, so `SearchCommands`
        // replaces that group and only one ⌘P item exists. A menu key equivalent is offered to the main menu before
        // the focused view's `keyDown`, and the terminal view does not claim ⌘P (`TerminalMenuKeyEquivalentTests`).
        case .quickOpen: Shortcut(key: "p", modifiers: [.command])
        case .findInFiles: findInFiles
        // ⇧⌘P, VS Code's command palette [design choice].
        case .findAction: Shortcut(key: "p", modifiers: [.command, .shift])
        default: nil
        }
    }

    /// Tool window keys and Maximize Terminal; `nil` otherwise.
    private static func kiteClassicToolWindowShortcut(for action: ShortcutAction) -> Shortcut? {
        switch action {
        // ⌘1 / ⌘2 / ⌘3, Xcode's navigator keys [design choice].
        case .showFilesToolWindow: showFilesToolWindow
        case .showChangesToolWindow: Shortcut(key: "2", modifiers: [.command])
        case .showChangesToolWindowAlternate: nil
        // ⌘4, the navigator key after Search's ⌘3 (step 47, PO-approved), the same in both presets.
        case .showRunToolWindow: showRunToolWindow
        case .showSearchToolWindow: showSearchToolWindow
        // ⌃`, VS Code's terminal toggle [design choice].
        case .showTerminalToolWindow: Shortcut(key: "`", modifiers: [.control])
        // ⇧⌘↩ (brief 42 A): free next to the commit key ⌘↩, which acts only in the Changes list and its field.
        case .toggleMaximizeTerminal: Shortcut(key: KeyEquivalent.return.character, modifiers: [.command, .shift])
        default: nil
        }
    }

    /// Terminal keys: prompts, agent turns, scrollback, Chat, tab moves, editor panes; `nil` otherwise.
    private static func kiteClassicTerminalShortcut(for action: ShortcutAction) -> Shortcut? {
        switch action {
        // ⌘↑ / ⌘↓ / ⌘K (plan 49 §7.4): Terminal.app's and VS Code's terminal keys.
        case .jumpToPreviousPrompt: jumpToPreviousPrompt
        case .jumpToNextPrompt: jumpToNextPrompt
        // ⌥⌘↑ / ⌥⌘↓, Previous / Next Agent Turn (G7), the same in both presets.
        case .jumpToPreviousAgentTurn: jumpToPreviousAgentTurn
        case .jumpToNextAgentTurn: jumpToNextAgentTurn
        // ⌘PgUp / ⌘PgDn / ⌘Home / ⌘End (KX-03), the same in both presets.
        case .scrollbackPageUp: scrollbackPageUp
        case .scrollbackPageDown: scrollbackPageDown
        case .scrollbackTop: scrollbackTop
        case .scrollbackBottom: scrollbackBottom
        case .clearTerminal: clearTerminal
        case .copyClean: copyClean
        case .openLastTerminalImage: openLastTerminalImage
        case .toggleChat: toggleChat // CHATVIEW, the same in both presets.
        case .moveTerminalTab: moveTerminalTab // TERMTAB, the same in both presets.
        case .splitEditorTab: splitEditorTab // SPLIT, the same in both presets.
        case .focusLeftEditorPane: focusLeftEditorPane
        case .focusRightEditorPane: focusRightEditorPane
        default: nil
        }
    }

    /// Editor keys: font size, preview, line actions, occurrences, folding; `nil` otherwise.
    private static func kiteClassicEditorShortcut(for action: ShortcutAction) -> Shortcut? {
        switch action {
        // ⌘+ / ⌘= / ⌘- / ⌘0, the zoom keys of Xcode, Terminal.app and browsers. They reach the main menu before the
        // terminal, which declines them (`TerminalZoomKeyEquivalentTests`). ⌘= needs no Shift on US layouts.
        case .codeFontBigger: Shortcut(key: "+", modifiers: [.command])
        case .codeFontBiggerAlternate: Shortcut(key: "=", modifiers: [.command])
        case .codeFontSmaller: Shortcut(key: "-", modifiers: [.command])
        case .codeFontActualSize: Shortcut(key: "0", modifiers: [.command])
        case .markdownPreview: markdownPreview
        // Unbound: ⌘⌫ keeps the system "delete to line start" in the editor [design choice].
        case .deleteLine: nil
        case .toggleLineComment: toggleLineComment
        case .duplicateLine: duplicateLine
        // ⌥⌘[ / ⌥⌘], Xcode's Move Line Up / Down [design choice].
        case .moveLineUp: Shortcut(key: "[", modifiers: [.option, .command])
        case .moveLineDown: Shortcut(key: "]", modifiers: [.option, .command])
        case .selectNextOccurrence: selectNextOccurrenceKiteClassic
        case .foldRegion: foldRegionKiteClassic
        case .unfoldRegion: unfoldRegionKiteClassic
        case .foldAll: foldAllKiteClassic
        case .unfoldAll: unfoldAllKiteClassic
        default: nil
        }
    }

    /// Git menu keys; `nil` otherwise.
    private static func kiteClassicGitShortcut(for action: ShortcutAction) -> Shortcut? {
        switch action {
        case .branches: branches
        case .stageAll: stageAll
        case .unstageAll: unstageAll
        case .commit: commit
        case .nextDiffHunk: nextDiffHunk
        case .previousDiffHunk: previousDiffHunk
        case .stageHunk: stageHunk
        case .discardHunk: discardHunk
        // ⌃⌥⌘R, Git > Review Session Changes (`GitCommands`), the same in both presets.
        case .reviewSessionChanges: reviewSessionChanges
        default: nil
        }
    }

    /// Window menu keys: coordinator, sessions board, projects; `nil` otherwise.
    private static func kiteClassicWindowShortcut(for action: ShortcutAction) -> Shortcut? {
        switch action {
        // ⌃⌥⌘A, Window > Coordinator (`ProjectRailCommands`), the same in both presets.
        case .openCoordinator: openCoordinator
        // ⌃⌥⌘D, Window > Coordinator Dashboard (`ProjectRailCommands`, HUBV2), the same in both presets.
        case .toggleCoordinatorDashboard: toggleCoordinatorDashboard
        // ⌃⌥⌘S / ⌃⌥⌘N, Window > AI Sessions / Next Session That Needs You (G3), the same in both presets.
        case .showSessionsBoard: showSessionsBoard
        case .nextSessionNeedingYou: nextSessionNeedingYou
        // ⌃⌘P, Window > Switch Project… (`ProjectRailCommands`), the same in both presets.
        case .switchProject: switchProject
        // ⌘` / ⇧⌘`, Window > Next / Previous Project (`ProjectRailCommands`, CMDBACKTICK), the same in both presets.
        case .nextProject: nextProject
        case .previousProject: previousProject
        // ⌥⌘1…⌥⌘9, Window > Go to Project N (`ProjectRailCommands`), the same in both presets.
        case .goToProject1: goToProject(1)
        case .goToProject2: goToProject(2)
        case .goToProject3: goToProject(3)
        case .goToProject4: goToProject(4)
        case .goToProject5: goToProject(5)
        case .goToProject6: goToProject(6)
        case .goToProject7: goToProject(7)
        case .goToProject8: goToProject(8)
        case .goToProject9: goToProject(9)
        default: nil
        }
    }
}
