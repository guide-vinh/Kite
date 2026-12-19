import Foundation
@testable import Kite
import Testing

/// The `Settings` table: every key has an English and a Vietnamese value, and the format strings keep their argument.
struct SettingsLocalizationTests {
    private static let keys: Set<String> = [
        "settings.tab.general", "settings.tab.appearance", "settings.tab.terminal", "settings.tab.shell",
        "settings.general.fileTree", "settings.general.showHidden", "settings.general.respectGitignore",
        "settings.general.fileTree.note", "settings.general.usesPreviewTab",
        "settings.general.usesPreviewTab.note",
        // Settings → Editor (step 44).
        "settings.tab.editor", "settings.editor.editing", "settings.editor.tabs", "settings.editor.onSave",
        "settings.editor.onSave.note", "settings.editor.softWrap", "settings.editor.softWrap.note",
        "settings.editor.showWhitespace", "settings.editor.showWhitespace.note", "settings.editor.autoClose",
        "settings.editor.tabWidth",
        "settings.editor.tabWidth.note",
        "settings.editor.tabWidth.value %lld",
        "settings.editor.autoClose.note", "settings.editor.trimTrailingWhitespace", "settings.editor.finalNewline",
        "settings.editor.trimTrailingWhitespace.note",
        // Settings → General → Open projects in (brief 42c).
        "settings.general.projects", "settings.general.openProjectsIn",
        "settings.general.openProjectsIn.currentWindow", "settings.general.openProjectsIn.newWindow",
        // Settings → General → Restore terminal tabs (step 43 B4).
        "settings.general.restoresTerminalTabs", "settings.general.restoresTerminalTabs.note",
        "settings.general.showsProjectIcons", "settings.general.showsProjectIcons.note",
        // Settings → General → Restore terminal output (brief 49 Peer 5, FR-TERM-25).
        "settings.general.restoresTerminalOutput", "settings.general.restoresTerminalOutput.note %@",
        // Settings → General → Terminal: shell integration and command history (brief 49 Peers 1 and 2).
        "settings.general.terminal", "settings.general.shellIntegration", "settings.general.shellIntegration.note",
        "settings.general.shellIntegration.unavailable %@", // Fix round 2, S2.
        "settings.general.commandHistory", "settings.general.commandHistory.note",
        // Settings → General → Updates (brief N1b).
        "settings.general.updates", "settings.general.checksForUpdates", "settings.general.checksForUpdates.note",
        "settings.general.checksForUpdates.unavailable",
        "settings.appearance.mode", "settings.appearance.mode.system", "settings.appearance.mode.light",
        "settings.appearance.mode.dark", "settings.appearance.theme", "settings.appearance.theme.card %@",
        "settings.appearance.editorSize", "settings.appearance.transparency", "settings.appearance.transparency.hint",
        "settings.appearance.pathBar", "settings.appearance.pathBar.hint",
        "settings.appearance.group.window", "settings.appearance.group.text", "settings.appearance.mode.hint",
        "settings.terminal.group.font",
        "settings.appearance.sidebarSize", "settings.appearance.sidebarSize.small",
        "settings.appearance.sidebarSize.medium", "settings.appearance.sidebarSize.large",
        "settings.appearance.sidebarSize.note",
        "settings.appearance.textSize", "settings.appearance.textSize.hint", "settings.appearance.textSize.small",
        "settings.appearance.textSize.medium", "settings.appearance.textSize.large",
        "settings.appearance.textSize.extraLarge",
        "settings.terminal.theme", "settings.terminal.theme.matchApp", "settings.terminal.font",
        "settings.terminal.font.system", "settings.terminal.size", "settings.terminal.size.value %@",
        "settings.terminal.preview", "settings.terminal.preview.accessibility",
        // Settings → Terminal → Behavior (step 50 W1, FR-SET-28–30).
        "settings.terminal.behavior", "settings.terminal.behavior.shiftReturn",
        "settings.terminal.behavior.shiftReturn.note", "settings.terminal.behavior.newTabFolder",
        "settings.terminal.behavior.newTabFolder.note", "settings.terminal.behavior.newTabFolder.project",
        "settings.terminal.behavior.newTabFolder.current", "settings.terminal.behavior.copyOnSelect",
        "settings.terminal.behavior.copyOnSelect.note", "settings.terminal.behavior.imageClick",
        "settings.terminal.behavior.imageClick.note", "settings.terminal.behavior.folderClick",
        "settings.terminal.behavior.folderClick.note",
        "settings.terminal.behavior.secureInput", "settings.terminal.behavior.secureInput.note",
        "settings.terminal.behavior.pasteImages", "settings.terminal.behavior.pasteImages.note",
        // Settings → Keymap (step 25 round A1).
        "settings.keymap.action.branches",
        "settings.keymap.action.stageAll",
        "settings.keymap.action.unstageAll",
        "settings.keymap.action.commit",
        "settings.keymap.action.nextDiffHunk",
        "settings.keymap.action.previousDiffHunk",
        "settings.keymap.action.stageHunk",
        "settings.keymap.action.discardHunk",
        "settings.keymap.action.closeTerminalTab", "settings.keymap.action.reopenClosedTab",
        "settings.keymap.action.codeFontActualSize",
        "settings.keymap.action.codeFontBigger", "settings.keymap.action.codeFontBiggerAlternate",
        "settings.keymap.action.codeFontSmaller", "settings.keymap.action.deleteLine",
        "settings.keymap.action.duplicateLine", "settings.keymap.action.find", "settings.keymap.action.findAction",
        "settings.keymap.action.findInFiles", "settings.keymap.action.findNext",
        "settings.keymap.action.findPrevious", "settings.keymap.action.goToLine",
        "settings.keymap.action.goToProject1", "settings.keymap.action.goToProject2",
        "settings.keymap.action.goToProject3", "settings.keymap.action.goToProject4",
        "settings.keymap.action.goToProject5", "settings.keymap.action.goToProject6",
        "settings.keymap.action.goToProject7", "settings.keymap.action.goToProject8",
        "settings.keymap.action.goToProject9",
        "settings.keymap.action.markdownPreview",
        "settings.keymap.action.selectNextOccurrence",
        "settings.keymap.action.foldRegion", "settings.keymap.action.unfoldRegion",
        "settings.keymap.action.foldAll", "settings.keymap.action.unfoldAll",
        "settings.keymap.action.moveLineDown", "settings.keymap.action.moveLineUp",
        "settings.keymap.action.moveToTrash", "settings.keymap.action.moveToTrashAlternate",
        "settings.keymap.action.newTerminalTab", "settings.keymap.action.newAISession",
        "settings.keymap.action.openFolder",
        "settings.keymap.action.openFile",
        "settings.general.aiSession.field", "settings.general.aiSession.note",
        "settings.general.aiAgents", // Step 50 X3c: the AI agents group in Settings → General (one group, step 52).
        "settings.keymap.action.reviewSessionChanges", // G2: Git → Review Session Changes.
        "settings.keymap.action.resumeAISession", // G4: File → Resume AI Session….
        "settings.keymap.action.resumeAllAISessions", // AUTORESUME: File → Resume All AI Sessions.
        "settings.keymap.action.sendToCoordinator", // G9: File → Send to Coordinator….
        "settings.keymap.action.newAISessionInWorktree", // G5: File → New AI Session in New Worktree….
        "settings.keymap.action.showSessionsBoard", "settings.keymap.action.nextSessionNeedingYou", // G3: Window.
        "settings.keymap.action.openCoordinator", // Step 52: Window → Coordinator, and the AI agents group's new rows.
        "settings.keymap.action.toggleCoordinatorDashboard", // HUBV2: Window → Coordinator Dashboard.
        "settings.general.aiAgents.namesSessions", "settings.general.aiAgents.namesSessions.note",
        "settings.general.aiAgents.resumesAfterUpdate", "settings.general.aiAgents.resumesAfterUpdate.note",
        "settings.general.aiAgents.coordinatorFolder", "settings.general.aiAgents.coordinatorFolder.none",
        "settings.general.aiAgents.coordinatorFolder.hint",
        "settings.general.aiAgents.coordinatorFolder.clear", "settings.general.aiAgents.coordinatorFolder.clear.help",
        "settings.general.aiAgents.coordinatorFolder.choose",
        "settings.general.aiAgents.coordinatorFolder.choose.help",
        // Chat view and Claude Code folder (CHATVIEW).
        "settings.general.aiAgents.chatView", "settings.general.aiAgents.chatView.hint",
        "settings.general.aiAgents.claudeFolder", "settings.general.aiAgents.claudeFolder.hint",
        "settings.general.aiAgents.claudeFolder.automatic", "settings.general.aiAgents.claudeFolder.reset",
        "settings.general.aiAgents.claudeFolder.reset.help", "settings.general.aiAgents.claudeFolder.choose",
        "settings.general.aiAgents.claudeFolder.choose.help",
        "settings.keymap.action.quickOpen", "settings.keymap.action.recentFiles", "settings.keymap.action.renameItem",
        "settings.keymap.action.replace", "settings.keymap.action.save", "settings.keymap.action.selectNextTab",
        "settings.keymap.action.selectNextTabAlternate", "settings.keymap.action.selectPreviousTab",
        "settings.keymap.action.selectPreviousTabAlternate", "settings.keymap.action.showChangesToolWindow",
        "settings.keymap.action.showChangesToolWindowAlternate", "settings.keymap.action.showFilesToolWindow",
        "settings.keymap.action.showRunToolWindow", // Step 47: View → Tool Windows → Run.
        "settings.keymap.action.showSearchToolWindow", "settings.keymap.action.showTerminalToolWindow",
        "settings.keymap.action.switchProject", "settings.keymap.action.toggleLineComment",
        "settings.keymap.action.nextProject", "settings.keymap.action.previousProject",
        "settings.keymap.action.toggleMaximizeTerminal",
        // Brief 49 Peer 4: the terminal's prompt and clear keys.
        "settings.keymap.action.jumpToPreviousPrompt", "settings.keymap.action.jumpToNextPrompt",
        "settings.keymap.action.jumpToPreviousAgentTurn", "settings.keymap.action.jumpToNextAgentTurn",
        "settings.keymap.action.clearTerminal",
        // KX-03: the terminal's scrollback keys.
        "settings.keymap.action.scrollbackPageUp", "settings.keymap.action.scrollbackPageDown",
        "settings.keymap.action.scrollbackTop", "settings.keymap.action.scrollbackBottom",
        // Step 50 A11: Copy Clean.
        "settings.keymap.action.copyClean",
        "settings.keymap.action.openLastTerminalImage",
        "settings.keymap.action.toggleChat",
        "settings.keymap.action.moveTerminalTab",
        "settings.keymap.action.splitEditorTab", // SPLIT.
        "settings.keymap.action.focusLeftEditorPane",
        "settings.keymap.action.focusRightEditorPane",
        // Brief 49 Peer 2: the command history popup.
        "settings.keymap.action.showCommandHistory",
        "settings.keymap.action.useSelectionForFind",
        "settings.keymap.column.action", "settings.keymap.column.shortcut", "settings.keymap.fixed",
        "settings.keymap.fixed.searchEverywhere", "settings.keymap.fixed.settings", "settings.keymap.noMatches",
        "settings.keymap.none",
        "settings.keymap.preset", "settings.keymap.preset.jetBrains", "settings.keymap.preset.kiteClassic",
        "settings.keymap.preset.note", "settings.keymap.search", "settings.keymap.search.prompt",
        "settings.keymap.shortcuts", "settings.tab.keymap", "settings.tabBar.accessibility",
    ]

    private func table(for language: String) throws -> [String: String] {
        let path = try #require(Bundle.main.path(
            forResource: "Settings",
            ofType: "strings",
            inDirectory: nil,
            forLocalization: language
        ))
        return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    @Test(arguments: ["en", "vi"])
    func everyKeyHasANonEmptyValue(language: String) throws {
        let table = try table(for: language)
        #expect(Set(table.keys) == Self.keys.union(TerminalEngineSettingsLocalizationTests.keys)
            .union(TerminalCursorSettingsTests.localizationKeys)
            .union(TerminalNotificationSettingsTests.localizationKeys)
            .union(GeneralSettingsDefaultAgentTests.localizationKeys)
            .union(MenuBarSessionsWiringTests.localizationKeys))
        for (key, value) in table {
            #expect(!value.isEmpty, "\(language) \(key)")
            #expect(value != key, "\(language) \(key)")
        }
    }

    @Test(arguments: ["en", "vi"])
    func formatStringsKeepTheirArgument(language: String) throws {
        let table = try table(for: language)
        for key in Self.keys where key.hasSuffix("%@") {
            #expect(table[key]?.contains("%@") == true, "\(language) \(key)")
        }
    }

    @Test func vietnameseLabelsAreTranslated() throws {
        let english = try table(for: "en")
        let vietnamese = try table(for: "vi")
        // Identical by design: the loanword "Terminal" (the tab and General's Terminal group), the unit "%@ pt" and
        // the product name "JetBrains (macOS)".
        let sameInBoth: Set = [
            "settings.tab.terminal", "settings.general.terminal", "settings.terminal.size.value %@",
            "settings.keymap.preset.jetBrains",
        ]
        for key in Self.keys.subtracting(sameInBoth) {
            #expect(english[key] != vietnamese[key], "\(key)")
        }
    }

    @Test func appearanceOptionsAndCardLabelReadTheTable() throws {
        let bundle = try LocalizationBundle.bundle(for: "vi")
        let card = String(
            format: bundle.localizedString(forKey: "settings.appearance.theme.card %@", value: nil, table: "Settings"),
            "Giấy"
        )
        #expect(card == "Chủ đề Giấy")
        let english = try LocalizationBundle.bundle(for: "en")
        let titles = ["system", "light", "dark"].map {
            english.localizedString(forKey: "settings.appearance.mode.\($0)", value: nil, table: "Settings")
        }
        #expect(titles == ["System", "Light", "Dark"])
    }

    /// Step 28 (Supervisor Q2): the sidebar row says it is relative to the UI text size.
    @Test func sidebarTextSizeLabelSaysItIsRelative() throws {
        #expect(try table(for: "en")["settings.appearance.sidebarSize"] == "Sidebar text size (relative)")
        #expect(try table(for: "vi")["settings.appearance.sidebarSize"] == "Cỡ chữ thanh bên (tương đối)")
    }
}
