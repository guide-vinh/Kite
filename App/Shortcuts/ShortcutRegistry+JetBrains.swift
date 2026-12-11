import SwiftUI

/// The "JetBrains (macOS)" preset (the default): IntelliJ IDEA's macOS keymap where Kite has the action, adapted where
/// Kite differs (no symbols: ⌘O stays Open Folder). The spec table is `docs/spec/02-functional.md` (FR-KEY-09).
extension ShortcutRegistry {
    static func jetBrainsShortcut(for action: ShortcutAction) -> Shortcut? {
        switch action {
        case .openFolder, .openFile, .newTerminalTab, .newAISession, .resumeAISession, .resumeAllAISessions,
             .sendToCoordinator, .newAISessionInWorktree, .showCommandHistory, .closeTerminalTab, .reopenClosedTab,
             .renameItem, .moveToTrash, .moveToTrashAlternate, .save:
            jetBrainsFileShortcut(for: action)
        case .find, .replace, .findNext, .findPrevious, .useSelectionForFind, .recentFiles, .goToLine, .selectNextTab,
             .selectPreviousTab, .selectNextTabAlternate, .selectPreviousTabAlternate, .quickOpen, .findInFiles,
             .findAction:
            jetBrainsFindShortcut(for: action)
        case .showFilesToolWindow, .showChangesToolWindow, .showChangesToolWindowAlternate, .showRunToolWindow,
             .showSearchToolWindow, .showTerminalToolWindow, .toggleMaximizeTerminal:
            jetBrainsToolWindowShortcut(for: action)
        case .jumpToPreviousPrompt, .jumpToNextPrompt, .jumpToPreviousAgentTurn, .jumpToNextAgentTurn,
             .scrollbackPageUp, .scrollbackPageDown, .scrollbackTop, .scrollbackBottom, .clearTerminal, .copyClean,
             .openLastTerminalImage, .toggleChat, .moveTerminalTab, .splitEditorTab, .focusLeftEditorPane,
             .focusRightEditorPane:
            jetBrainsTerminalShortcut(for: action)
        case .codeFontBigger, .codeFontBiggerAlternate, .codeFontSmaller, .codeFontActualSize, .markdownPreview,
             .deleteLine, .toggleLineComment, .duplicateLine, .moveLineUp, .moveLineDown, .selectNextOccurrence,
             .foldRegion, .unfoldRegion, .foldAll, .unfoldAll:
            jetBrainsEditorShortcut(for: action)
        case .branches, .stageAll, .unstageAll, .commit, .nextDiffHunk, .previousDiffHunk, .stageHunk, .discardHunk,
             .reviewSessionChanges:
            jetBrainsGitShortcut(for: action)
        case .openCoordinator, .toggleCoordinatorDashboard, .showSessionsBoard, .nextSessionNeedingYou, .switchProject,
             .nextProject, .previousProject, .goToProject1, .goToProject2, .goToProject3, .goToProject4, .goToProject5,
             .goToProject6, .goToProject7, .goToProject8, .goToProject9:
            jetBrainsWindowShortcut(for: action)
        }
    }

    /// File menu keys: folders, files, terminal tabs, AI sessions, rename, trash, save; `nil` otherwise.
    private static func jetBrainsFileShortcut(for action: ShortcutAction) -> Shortcut? {
        switch action {
        // ⌘O stays Open Folder (IntelliJ: Go to Class; Kite has no symbols) [design choice].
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
        // ⇧F6, IntelliJ's Rename; Return does nothing new in the tree.
        case .renameItem: Shortcut(key: functionKey6, modifiers: [.shift])
        case .moveToTrash: moveToTrash
        // ⌫ alone, IntelliJ's Delete in the Project view; only the focused tree list handles it.
        case .moveToTrashAlternate: Shortcut(key: KeyEquivalent.delete.character, modifiers: [])
        case .save: save
        default: nil
        }
    }

    /// Find and navigate keys: find, replace, recent files, tabs, Go to File, Find Action; `nil` otherwise.
    private static func jetBrainsFindShortcut(for action: ShortcutAction) -> Shortcut? {
        switch action {
        case .find: find
        // ⌘R, IntelliJ's Replace.
        case .replace: Shortcut(key: "r", modifiers: [.command])
        case .findNext: findNext
        case .findPrevious: findPrevious
        // Unbound: ⌘E is Recent Files.
        case .useSelectionForFind: nil
        // ⌘E, IntelliJ's Recent Files.
        case .recentFiles: Shortcut(key: "e", modifiers: [.command])
        case .goToLine: goToLine
        case .selectNextTab: selectNextTab
        case .selectPreviousTab: selectPreviousTab
        case .selectNextTabAlternate: selectNextTabAlternate
        case .selectPreviousTabAlternate: selectPreviousTabAlternate
        // ⇧⌘O, IntelliJ's Go to File.
        case .quickOpen: Shortcut(key: "o", modifiers: [.command, .shift])
        case .findInFiles: findInFiles
        // ⇧⌘A, IntelliJ's Find Action.
        case .findAction: Shortcut(key: "a", modifiers: [.command, .shift])
        default: nil
        }
    }

    /// Tool window keys and Maximize Terminal; `nil` otherwise.
    private static func jetBrainsToolWindowShortcut(for action: ShortcutAction) -> Shortcut? {
        switch action {
        case .showFilesToolWindow: showFilesToolWindow
        // ⌘0, IntelliJ's Commit tool window; ⌘9 (its Git tool window) is the second key, a hidden alias.
        case .showChangesToolWindow: Shortcut(key: "0", modifiers: [.command])
        case .showChangesToolWindowAlternate: Shortcut(key: "9", modifiers: [.command])
        // ⌘4 (IntelliJ's Run tool window key), the same as Kite classic (step 47).
        case .showRunToolWindow: showRunToolWindow
        case .showSearchToolWindow: showSearchToolWindow
        // ⌥F12, IntelliJ's Terminal tool window.
        case .showTerminalToolWindow: Shortcut(key: functionKey12, modifiers: [.option])
        // ⇧⌘', IntelliJ's Maximize Tool Window (brief 42 A).
        case .toggleMaximizeTerminal: Shortcut(key: "'", modifiers: [.command, .shift])
        default: nil
        }
    }

    /// Terminal keys: prompts, agent turns, scrollback, Chat, tab moves, editor panes; `nil` otherwise.
    private static func jetBrainsTerminalShortcut(for action: ShortcutAction) -> Shortcut? {
        switch action {
        // ⌘↑ / ⌘↓ / ⌘K (plan 49 §7.4), the same in both presets; IntelliJ's terminal has no prompt keys.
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
    private static func jetBrainsEditorShortcut(for action: ShortcutAction) -> Shortcut? {
        switch action {
        // ⌃⇧= / ⌃⇧- / ⌃⇧0, IntelliJ's editor zoom keys [requirement]: ⌘0 is the Changes tool window here.
        case .codeFontBigger: Shortcut(key: "=", modifiers: [.control, .shift])
        case .codeFontBiggerAlternate: nil
        case .codeFontSmaller: Shortcut(key: "-", modifiers: [.control, .shift])
        case .codeFontActualSize: Shortcut(key: "0", modifiers: [.control, .shift])
        case .markdownPreview: markdownPreview
        // ⌘⌫, IntelliJ's Delete Line, in the editor only: the same key as the tree's Move to Trash, which acts only
        // with tree focus (contexts disjoint).
        case .deleteLine: moveToTrash
        case .toggleLineComment: toggleLineComment
        case .duplicateLine: duplicateLine
        // ⌥⇧↑ / ⌥⇧↓, IntelliJ's Move Line Up / Down.
        case .moveLineUp: Shortcut(key: KeyEquivalent.upArrow.character, modifiers: [.option, .shift])
        case .moveLineDown: Shortcut(key: KeyEquivalent.downArrow.character, modifiers: [.option, .shift])
        case .selectNextOccurrence: selectNextOccurrenceJetBrains
        case .foldRegion: foldRegionJetBrains
        case .unfoldRegion: unfoldRegionJetBrains
        case .foldAll: foldAllJetBrains
        case .unfoldAll: unfoldAllJetBrains
        default: nil
        }
    }

    /// Git menu keys; `nil` otherwise.
    private static func jetBrainsGitShortcut(for action: ShortcutAction) -> Shortcut? {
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
    private static func jetBrainsWindowShortcut(for action: ShortcutAction) -> Shortcut? {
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
