@testable import Kite
import SwiftUI
import Testing

/// Both presets against literal tables: Kite classic returns exactly the shortcuts Kite had before presets for every
/// existing action (regression), and JetBrains (macOS) matches the spec table (FR-KEY-09).
struct KeymapPresetTableTests {
    private static let delete = KeyEquivalent.delete.character
    private static let tab = KeyEquivalent.tab.character

    /// Every action that existed before presets, with its shortcut at base commit b559da8.
    private static let shortcutsBeforePresets: [(ShortcutAction, Shortcut)] = [
        (.openFolder, Shortcut(key: "o", modifiers: [.command])),
        (.newTerminalTab, Shortcut(key: "t", modifiers: [.command])),
        (.closeTerminalTab, Shortcut(key: "w", modifiers: [.command])),
        (.renameItem, Shortcut(key: KeyEquivalent.return.character, modifiers: [])),
        (.moveToTrash, Shortcut(key: delete, modifiers: [.command])),
        (.save, Shortcut(key: "s", modifiers: [.command])),
        (.find, Shortcut(key: "f", modifiers: [.command])),
        (.findNext, Shortcut(key: "g", modifiers: [.command])),
        (.findPrevious, Shortcut(key: "g", modifiers: [.command, .shift])),
        (.useSelectionForFind, Shortcut(key: "e", modifiers: [.command])),
        (.selectNextTab, Shortcut(key: "]", modifiers: [.command, .shift])),
        (.selectPreviousTab, Shortcut(key: "[", modifiers: [.command, .shift])),
        (.selectNextTabAlternate, Shortcut(key: tab, modifiers: [.control])),
        (.selectPreviousTabAlternate, Shortcut(key: tab, modifiers: [.control, .shift])),
        (.quickOpen, Shortcut(key: "p", modifiers: [.command])),
        (.findInFiles, Shortcut(key: "f", modifiers: [.command, .shift])),
        (.codeFontBigger, Shortcut(key: "+", modifiers: [.command])),
        (.codeFontBiggerAlternate, Shortcut(key: "=", modifiers: [.command])),
        (.codeFontSmaller, Shortcut(key: "-", modifiers: [.command])),
        (.codeFontActualSize, Shortcut(key: "0", modifiers: [.command])),
    ] + goToProjectShortcuts

    /// ⌘PgUp / ⌘PgDn / ⌘Home / ⌘End (KX-03, the terminal's scrollback keys), the same in both presets.
    private static let scrollbackShortcuts: [(ShortcutAction, Shortcut?)] = [
        (.scrollbackPageUp, Shortcut(key: KeyEquivalent.pageUp.character, modifiers: [.command])),
        (.scrollbackPageDown, Shortcut(key: KeyEquivalent.pageDown.character, modifiers: [.command])),
        (.scrollbackTop, Shortcut(key: KeyEquivalent.home.character, modifiers: [.command])),
        (.scrollbackBottom, Shortcut(key: KeyEquivalent.end.character, modifiers: [.command])),
    ]

    /// ⌥⌘1…⌥⌘9 (Window > Go to Project N): main's pre-preset `ShortcutRegistry` at b8967c8 (project rail step A),
    /// the same in both presets.
    private static let goToProjectShortcuts: [(ShortcutAction, Shortcut)] = (1 ... 9).compactMap { slot in
        ShortcutAction.goToProject(slot: slot).map {
            ($0, Shortcut(key: Character(String(slot)), modifiers: [.option, .command]))
        }
    }

    @Test func kiteClassicKeepsEveryShortcutFromBeforePresets() {
        let classic = ShortcutRegistry.keymap(for: .kiteClassic)
        for (action, expected) in Self.shortcutsBeforePresets {
            #expect(classic.shortcut(for: action) == expected, "\(action)")
        }
    }

    /// The classic keys of the actions new in this step (spec table column C).
    @Test func kiteClassicNewActions() {
        let classic = ShortcutRegistry.keymap(for: .kiteClassic)
        let expected: [(ShortcutAction, Shortcut?)] = [
            (.openFile, Shortcut(key: "o", modifiers: [.option, .command])),
            (.moveToTrashAlternate, nil),
            (.replace, Shortcut(key: "f", modifiers: [.option, .command])),
            (.recentFiles, nil),
            (.goToLine, Shortcut(key: "l", modifiers: [.command])),
            (.findAction, Shortcut(key: "p", modifiers: [.command, .shift])),
            (.showFilesToolWindow, Shortcut(key: "1", modifiers: [.command])),
            (.showChangesToolWindow, Shortcut(key: "2", modifiers: [.command])),
            (.showChangesToolWindowAlternate, nil),
            (.showRunToolWindow, Shortcut(key: "4", modifiers: [.command])), // Step 47, both presets.
            (.showSearchToolWindow, Shortcut(key: "3", modifiers: [.command])),
            (.showTerminalToolWindow, Shortcut(key: "`", modifiers: [.control])),
            (.toggleMaximizeTerminal, Shortcut(key: KeyEquivalent.return.character, modifiers: [.command, .shift])),
            (.deleteLine, nil),
            (.toggleLineComment, Shortcut(key: "/", modifiers: [.command])),
            (.duplicateLine, Shortcut(key: "d", modifiers: [.command])),
            (.moveLineUp, Shortcut(key: "[", modifiers: [.option, .command])),
            (.moveLineDown, Shortcut(key: "]", modifiers: [.option, .command])),
            (.selectNextOccurrence, Shortcut(key: "e", modifiers: [.option, .command])),
            (.foldRegion, Shortcut(key: KeyEquivalent.leftArrow.character, modifiers: [.option, .command])),
            (.unfoldRegion, Shortcut(key: KeyEquivalent.rightArrow.character, modifiers: [.option, .command])),
            (.foldAll, Shortcut(key: KeyEquivalent.leftArrow.character, modifiers: [.option, .shift, .command])),
            (.unfoldAll, Shortcut(key: KeyEquivalent.rightArrow.character, modifiers: [.option, .shift, .command])),
            (.branches, Shortcut(key: "`", modifiers: [.control, .shift])),
            (.stageAll, Shortcut(key: "s", modifiers: [.option, .command])),
            (.unstageAll, Shortcut(key: "u", modifiers: [.option, .command])),
            (.commit, Shortcut(key: KeyEquivalent.return.character, modifiers: [.command])),
            (.nextDiffHunk, Shortcut(key: KeyEquivalent.downArrow.character, modifiers: [.option])),
            (.previousDiffHunk, Shortcut(key: KeyEquivalent.upArrow.character, modifiers: [.option])),
            (.stageHunk, Shortcut(key: "s", modifiers: [.option])),
            (.discardHunk, Shortcut(key: KeyEquivalent.delete.character, modifiers: [.option])),
            (.switchProject, Shortcut(key: "p", modifiers: [.control, .command])),
            (.nextProject, Shortcut(key: "`", modifiers: [.command])), // CMDBACKTICK.
            (.previousProject, Shortcut(key: "`", modifiers: [.shift, .command])),
            (.openCoordinator, Shortcut(key: "a", modifiers: [.control, .option, .command])),
            (.toggleCoordinatorDashboard, Shortcut(key: "d", modifiers: [.control, .option, .command])), // HUBV2.
            (.reviewSessionChanges, Shortcut(key: "r", modifiers: [.control, .option, .command])), // G2.
            (.showSessionsBoard, Shortcut(key: "s", modifiers: [.control, .option, .command])), // G3.
            (.nextSessionNeedingYou, Shortcut(key: "n", modifiers: [.control, .option, .command])), // G3.
            (.newAISession, Shortcut(key: "t", modifiers: [.command, .shift])),
            (.resumeAISession, Shortcut(key: "t", modifiers: [.control, .option, .command])), // G4.
            (.resumeAllAISessions, Shortcut(key: "t", modifiers: [.control, .option, .shift, .command])), // AUTORESUME.
            (.sendToCoordinator, Shortcut(key: "h", modifiers: [.control, .option, .command])), // G9.
            (.newAISessionInWorktree, Shortcut(key: "t", modifiers: [.control, .shift, .command])), // G5.
            (.showCommandHistory, Shortcut(key: "h", modifiers: [.command, .shift])),
            (.markdownPreview, Shortcut(key: "v", modifiers: [.command, .shift])),
            (.jumpToPreviousPrompt, Shortcut(key: KeyEquivalent.upArrow.character, modifiers: [.command])),
            (.jumpToNextPrompt, Shortcut(key: KeyEquivalent.downArrow.character, modifiers: [.command])),
            (.clearTerminal, Shortcut(key: "k", modifiers: [.command])),
            (.copyClean, Shortcut(key: "c", modifiers: [.option, .command])),
            (.openLastTerminalImage, Shortcut(key: "i", modifiers: [.option, .command])),
            (.toggleChat, Shortcut(key: "c", modifiers: [.control, .command])), // CHATVIEW.
            (.moveTerminalTab, Shortcut(key: "t", modifiers: [.control, .command])), // TERMTAB.
            (.reopenClosedTab, Shortcut(key: "t", modifiers: [.option, .shift, .command])), // REOPENTAB.
            (.splitEditorTab, Shortcut(key: "\\", modifiers: [.command])), // SPLIT.
            (.focusLeftEditorPane, Shortcut(key: KeyEquivalent.leftArrow.character, modifiers: [.control, .command])),
            (.focusRightEditorPane, Shortcut(key: KeyEquivalent.rightArrow.character, modifiers: [.control, .command])),
            (.jumpToPreviousAgentTurn, Shortcut(key: KeyEquivalent.upArrow.character, modifiers: [.option, .command])),
            (.jumpToNextAgentTurn, Shortcut(key: KeyEquivalent.downArrow.character, modifiers: [.option, .command])),
        ] + Self.scrollbackShortcuts
        for (action, shortcut) in expected {
            #expect(classic.shortcut(for: action) == shortcut, "\(action)")
        }
        let covered = Set(Self.shortcutsBeforePresets.map(\.0) + expected.map(\.0))
        #expect(covered == Set(ShortcutAction.allCases), "every action is checked")
    }

    /// The JetBrains (macOS) column of the spec table, for every action.
    @Test func jetBrainsMatchesTheSpecTable() {
        let jetBrains = ShortcutRegistry.keymap(for: .jetBrains)
        let f6 = ShortcutRegistry.functionKey6
        let f12 = ShortcutRegistry.functionKey12
        let expected: [(ShortcutAction, Shortcut?)] = [
            (.openFolder, Shortcut(key: "o", modifiers: [.command])),
            (.openFile, Shortcut(key: "o", modifiers: [.option, .command])),
            (.newTerminalTab, Shortcut(key: "t", modifiers: [.command])),
            (.newAISession, Shortcut(key: "t", modifiers: [.command, .shift])),
            (.resumeAISession, Shortcut(key: "t", modifiers: [.control, .option, .command])), // G4.
            (.resumeAllAISessions, Shortcut(key: "t", modifiers: [.control, .option, .shift, .command])), // AUTORESUME.
            (.sendToCoordinator, Shortcut(key: "h", modifiers: [.control, .option, .command])), // G9.
            (.newAISessionInWorktree, Shortcut(key: "t", modifiers: [.control, .shift, .command])), // G5.
            (.showCommandHistory, Shortcut(key: "h", modifiers: [.command, .shift])),
            (.closeTerminalTab, Shortcut(key: "w", modifiers: [.command])),
            (.reopenClosedTab, Shortcut(key: "t", modifiers: [.option, .shift, .command])), // REOPENTAB.
            (.renameItem, Shortcut(key: f6, modifiers: [.shift])),
            (.moveToTrash, Shortcut(key: Self.delete, modifiers: [.command])),
            (.moveToTrashAlternate, Shortcut(key: Self.delete, modifiers: [])),
            (.save, Shortcut(key: "s", modifiers: [.command])),
            (.find, Shortcut(key: "f", modifiers: [.command])),
            (.replace, Shortcut(key: "r", modifiers: [.command])),
            (.findNext, Shortcut(key: "g", modifiers: [.command])),
            (.findPrevious, Shortcut(key: "g", modifiers: [.command, .shift])),
            (.useSelectionForFind, nil),
            (.recentFiles, Shortcut(key: "e", modifiers: [.command])),
            (.goToLine, Shortcut(key: "l", modifiers: [.command])),
            (.selectNextTab, Shortcut(key: "]", modifiers: [.command, .shift])),
            (.selectPreviousTab, Shortcut(key: "[", modifiers: [.command, .shift])),
            (.selectNextTabAlternate, Shortcut(key: Self.tab, modifiers: [.control])),
            (.selectPreviousTabAlternate, Shortcut(key: Self.tab, modifiers: [.control, .shift])),
            (.quickOpen, Shortcut(key: "o", modifiers: [.command, .shift])),
            (.findInFiles, Shortcut(key: "f", modifiers: [.command, .shift])),
            (.findAction, Shortcut(key: "a", modifiers: [.command, .shift])),
            (.showFilesToolWindow, Shortcut(key: "1", modifiers: [.command])),
            (.showChangesToolWindow, Shortcut(key: "0", modifiers: [.command])),
            (.showChangesToolWindowAlternate, Shortcut(key: "9", modifiers: [.command])),
            (.showRunToolWindow, Shortcut(key: "4", modifiers: [.command])), // Step 47, both presets.
            (.showSearchToolWindow, Shortcut(key: "3", modifiers: [.command])),
            (.showTerminalToolWindow, Shortcut(key: f12, modifiers: [.option])),
            (.toggleMaximizeTerminal, Shortcut(key: "'", modifiers: [.command, .shift])),
            (.jumpToPreviousPrompt, Shortcut(key: KeyEquivalent.upArrow.character, modifiers: [.command])),
            (.jumpToNextPrompt, Shortcut(key: KeyEquivalent.downArrow.character, modifiers: [.command])),
            (.clearTerminal, Shortcut(key: "k", modifiers: [.command])),
            (.copyClean, Shortcut(key: "c", modifiers: [.option, .command])),
            (.openLastTerminalImage, Shortcut(key: "i", modifiers: [.option, .command])),
            (.toggleChat, Shortcut(key: "c", modifiers: [.control, .command])), // CHATVIEW.
            (.moveTerminalTab, Shortcut(key: "t", modifiers: [.control, .command])), // TERMTAB.
            (.splitEditorTab, Shortcut(key: "\\", modifiers: [.command])), // SPLIT.
            (.focusLeftEditorPane, Shortcut(key: KeyEquivalent.leftArrow.character, modifiers: [.control, .command])),
            (.focusRightEditorPane, Shortcut(key: KeyEquivalent.rightArrow.character, modifiers: [.control, .command])),
            (.jumpToPreviousAgentTurn, Shortcut(key: KeyEquivalent.upArrow.character, modifiers: [.option, .command])),
            (.jumpToNextAgentTurn, Shortcut(key: KeyEquivalent.downArrow.character, modifiers: [.option, .command])),
            (.codeFontBigger, Shortcut(key: "=", modifiers: [.control, .shift])),
            (.codeFontBiggerAlternate, nil),
            (.codeFontSmaller, Shortcut(key: "-", modifiers: [.control, .shift])),
            (.codeFontActualSize, Shortcut(key: "0", modifiers: [.control, .shift])),
            (.markdownPreview, Shortcut(key: "v", modifiers: [.command, .shift])),
            (.deleteLine, Shortcut(key: Self.delete, modifiers: [.command])),
            (.toggleLineComment, Shortcut(key: "/", modifiers: [.command])),
            (.duplicateLine, Shortcut(key: "d", modifiers: [.command])),
            (.moveLineUp, Shortcut(key: KeyEquivalent.upArrow.character, modifiers: [.option, .shift])),
            (.moveLineDown, Shortcut(key: KeyEquivalent.downArrow.character, modifiers: [.option, .shift])),
            (.selectNextOccurrence, Shortcut(key: "g", modifiers: [.control])),
            (.foldRegion, Shortcut(key: "-", modifiers: [.command])),
            (.unfoldRegion, Shortcut(key: "=", modifiers: [.command])),
            (.foldAll, Shortcut(key: "-", modifiers: [.command, .shift])),
            (.unfoldAll, Shortcut(key: "=", modifiers: [.command, .shift])),
            (.branches, Shortcut(key: "`", modifiers: [.control, .shift])),
            (.stageAll, Shortcut(key: "s", modifiers: [.option, .command])),
            (.unstageAll, Shortcut(key: "u", modifiers: [.option, .command])),
            (.commit, Shortcut(key: KeyEquivalent.return.character, modifiers: [.command])),
            (.nextDiffHunk, Shortcut(key: KeyEquivalent.downArrow.character, modifiers: [.option])),
            (.previousDiffHunk, Shortcut(key: KeyEquivalent.upArrow.character, modifiers: [.option])),
            (.stageHunk, Shortcut(key: "s", modifiers: [.option])),
            (.discardHunk, Shortcut(key: KeyEquivalent.delete.character, modifiers: [.option])),
            (.switchProject, Shortcut(key: "p", modifiers: [.control, .command])),
            (.nextProject, Shortcut(key: "`", modifiers: [.command])), // CMDBACKTICK.
            (.previousProject, Shortcut(key: "`", modifiers: [.shift, .command])),
            (.openCoordinator, Shortcut(key: "a", modifiers: [.control, .option, .command])),
            (.toggleCoordinatorDashboard, Shortcut(key: "d", modifiers: [.control, .option, .command])), // HUBV2.
            (.reviewSessionChanges, Shortcut(key: "r", modifiers: [.control, .option, .command])), // G2.
            (.showSessionsBoard, Shortcut(key: "s", modifiers: [.control, .option, .command])), // G3.
            (.nextSessionNeedingYou, Shortcut(key: "n", modifiers: [.control, .option, .command])), // G3.
        ] + Self.goToProjectShortcuts.map { ($0.0, Optional($0.1)) } + Self.scrollbackShortcuts
        for (action, shortcut) in expected {
            #expect(jetBrains.shortcut(for: action) == shortcut, "\(action)")
        }
        #expect(Set(expected.map(\.0)) == Set(ShortcutAction.allCases), "every action is checked")
    }

    @Test func settingsIsTheFixedCommandComma() {
        #expect(FixedShortcut.settings.shortcut == Shortcut(key: ",", modifiers: [.command]))
    }
}
