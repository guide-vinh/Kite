import AppKit
import CoreKit
@testable import Kite
import Testing

/// The buttons that hide and show the terminal panel (ADR 2026-12-08 terminal-panel-buttons): what a click does to the
/// tool windows and who gets the keyboard, in a workspace's view models, and the buttons' texts.
@MainActor
struct TerminalPanelButtonsTests {
    @MainActor
    private final class Harness {
        let store = FakeSettingsStore()
        let toolWindows: ToolWindowsViewModel
        var hasEditorTab = true
        var isTerminalFocused = false
        private(set) var editorFocusCalls = 0

        init(project: URL? = nil) {
            store.set(true, for: AppSettings.sidebarVisible)
            store.set(true, for: AppSettings.terminalVisible)
            toolWindows = ToolWindowsViewModel(store: store, projectURL: project)
            toolWindows.isTerminalFocused = { [weak self] in self?.isTerminalFocused ?? false }
            toolWindows.focusEditor = { [weak self] in
                guard let self, hasEditorTab else { return false }
                editorFocusCalls += 1
                return true
            }
        }
    }

    enum Owner: CaseIterable, Sendable {
        case terminal, editor, sidebar
    }

    private let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)

    @Test(arguments: Owner.allCases, [true, false])
    func oneClickHidesWhoeverHasTheKeyboard(owner: Owner, hasEditorTab: Bool) {
        let harness = Harness()
        harness.hasEditorTab = hasEditorTab
        harness.isTerminalFocused = owner == .terminal
        harness.toolWindows.updateFocus(.files, isFocused: owner == .sidebar)
        harness.toolWindows.setTerminalPanelShown(false)
        #expect(!harness.toolWindows.isTerminalVisible)
        #expect(!harness.store.value(for: AppSettings.terminalVisible), "stored as the key stores it")
        #expect(harness.toolWindows.isSidebarVisible, "only the panel hides")
        #expect(harness.editorFocusCalls == (hasEditorTab ? 1 : 0))
        #expect(harness.toolWindows.focusRequest(for: .files) == (hasEditorTab ? 0 : 1))
        #expect(harness.toolWindows.focusRequest(for: .terminal) == 0, "never the hidden panel")
    }

    @Test func oneClickShowsAndFocuses() {
        let harness = Harness()
        harness.toolWindows.hide(.terminal)
        harness.toolWindows.setTerminalPanelShown(true)
        #expect(harness.toolWindows.isTerminalVisible)
        #expect(harness.store.value(for: AppSettings.terminalVisible))
        #expect(harness.toolWindows.focusRequest(for: .terminal) == 1)
    }

    /// From maximized: the layout it replaced comes back without the panel, whether that layout had it or not.
    @Test(arguments: [true, false])
    func hidingFromMaximizedRestoresTheLayoutWithoutThePanel(panelWasShown: Bool) {
        let harness = Harness(project: project)
        if !panelWasShown {
            harness.toolWindows.hide(.terminal)
        }
        harness.toolWindows.maximizeTerminal()
        harness.isTerminalFocused = true
        harness.toolWindows.setTerminalPanelShown(false)
        #expect(!harness.toolWindows.isMaximized)
        #expect(!harness.toolWindows.isTerminalVisible)
        #expect(harness.toolWindows.isSidebarVisible)
        #expect(harness.editorFocusCalls == 1)
        #expect(harness.store.value(for: AppSettings.terminalMaximizedProjects).isEmpty)
        #expect(!harness.store.value(for: AppSettings.terminalVisible))
    }

    /// With the editor area maximized the panel is hidden: the toggle is off, and a click restores and shows it.
    @Test func showingFromAMaximizedEditorAreaRestoresTheLayout() {
        let harness = Harness(project: project)
        harness.toolWindows.maximizeEditor()
        #expect(!harness.toolWindows.isTerminalVisible)
        harness.toolWindows.setTerminalPanelShown(true)
        #expect(!harness.toolWindows.isMaximized)
        #expect(harness.toolWindows.isTerminalVisible)
        #expect(harness.toolWindows.focusRequest(for: .terminal) == 1)
    }

    @Test func aClickClosesTheOpenCardFirst() {
        let workspace = WorkspaceFixture().makeWorkspace(project: project)
        workspace.toolWindows.show(.terminal)
        workspace.showFindInFiles()
        workspace.setTerminalPanelShown(false)
        #expect(!workspace.findPopup.isPresented)
        #expect(!workspace.toolWindows.isTerminalVisible)
    }

    @Test func asEditorTabsNothingChanges() async {
        let workspace = WorkspaceFixture().makeWorkspace(project: project)
        workspace.toolWindows.show(.terminal)
        await workspace.showTerminalsAsTabs().value
        #expect(workspace.terminal.showsTerminalsAsTabs)
        workspace.setTerminalPanelShown(false)
        #expect(workspace.toolWindows.isTerminalVisible, "the stored state of the split layout is kept")
    }

    @Test(arguments: KeymapPreset.allCases)
    func tooltipsNameThePresetKeyInBothLanguages(preset: KeymapPreset) throws {
        let keymap = ShortcutRegistry.keymap(for: preset)
        for (language, hide, show) in [
            ("en", "Hide Terminal", "Show Terminal"),
            ("vi", "Ẩn Terminal", "Hiện Terminal"),
        ] {
            let bundle = try LocalizationBundle.bundle(for: language)
            let locale = Locale(identifier: language)
            let key = try #require(keymap.shortcut(for: ToolWindow.terminal.shortcutAction))
                .displayText(bundle: bundle, locale: locale)
            #expect(key == (preset == .jetBrains ? "⌥F12" : "⌃backtick"))
            let unbound = Keymap(preset: preset, bindings: [])
            for (isShown, name) in [(true, hide), (false, show)] {
                #expect(TerminalPanelHelpText.help(isShown: isShown, keymap: keymap, bundle: bundle, locale: locale)
                    == "\(name) (\(key))")
                #expect(TerminalPanelHelpText.help(isShown: isShown, keymap: unbound, bundle: bundle, locale: locale)
                    == name)
            }
            #expect(TerminalPanelHelpText.toggleLabel(bundle: bundle, locale: locale)
                == (language == "en" ? "Terminal Panel" : "Khung Terminal"))
        }
    }

    @Test(arguments: [SymbolName.terminalPanel, SymbolName.hideTerminal])
    func theGlyphsExist(name: String) {
        #expect(NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil)
    }
}
