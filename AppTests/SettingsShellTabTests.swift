import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Step 50 (DECISIONS 2026-11-14): Settings → Terminal split into Terminal (theme, font, cursor, preview) and Shell
/// (Behaviour, then the Kite terminal group). Shell sits right after Terminal, has its own title (EN "Shell", VI "Dòng
/// lệnh") and glyph, and Search Everywhere's settings catalog opens the moved rows on Shell and the cursor rows on
/// Terminal, focusing the real control (real key-down events through the hosting window, `RealKeyEvent`). Step 50
/// X3c: the ⌘V image switch opens General (its AI agents group).
@MainActor
struct SettingsShellTabTests {
    @Test func shellComesRightAfterTerminal() {
        #expect(SettingsTab.allCases == [.general, .editor, .appearance, .terminal, .shell, .keymap])
        #expect(SettingsTab.shell.symbolName == SymbolName.settingsShell)
        #expect(SettingsTab.shell.symbolName != SettingsTab.terminal.symbolName)
    }

    @Test(arguments: ["en", "vi"])
    func shellAndTerminalTitles(language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        #expect(SettingsTab.shell.title(bundle: bundle, locale: locale) == (language == "en" ? "Shell" : "Dòng lệnh"))
        #expect(SettingsTab.terminal.title(bundle: bundle, locale: locale) == "Terminal")
    }

    @Test func catalogPutsTheLooksOnTerminalAndTheBehaviourOnShell() {
        #expect(SettingsControl.allCases.filter { $0.tab == .terminal } == [
            .terminalTheme, .terminalFont, .terminalFontSize, .terminalCursorShape, .terminalCursorBlinks,
        ])
        #expect(SettingsControl.allCases.filter { $0.tab == .shell } == [
            .shiftReturnSendsNewline, .terminalNewTabFolder, .terminalCopiesOnSelect, .terminalOpensImagePathsOnClick,
            .terminalOpensFolderPathsOnClick, .terminalSecureInput, .optionAsMeta, .scrollbackLines,
            .scrollsToBottomOnInput, // AUDIT3 ST17.
        ])
        #expect(SettingsControl.terminalPastesImagesIntoAgents.tab == .general, "step 50 X3c: General's AI agents")
    }

    @Test(arguments: ["en", "vi"])
    func terminalAndShellControlsAreLocalized(language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        for control in SettingsControl.allCases where [.terminal, .shell].contains(control.tab) {
            let title = control.title(bundle: bundle, locale: locale)
            #expect(!title.isEmpty && !title.hasPrefix("settings."), "\(control) \(language)")
            let keywords = control.keywords(bundle: bundle, locale: locale)
            #expect(!keywords.contains("searchEverywhere."), "\(control) \(language)")
            #expect(keywords.hasPrefix(control.tab.title(bundle: bundle, locale: locale)), "\(control) \(language)")
        }
    }

    @Test func showingAMovedRowOpensShell() {
        let navigation = SettingsNavigationViewModel(selectedTab: .terminal)
        navigation.show(.terminalCopiesOnSelect)
        #expect(navigation.selectedTab == .shell)
        navigation.show(.terminalCursorShape)
        #expect(navigation.selectedTab == .terminal)
    }

    /// From General, Search Everywhere's "Copy on select" row opens Shell and focuses the switch; Space flips it.
    @Test func navigationOpensShellAndSpaceFlipsCopyOnSelect() async throws {
        let harness = Harness()
        defer { harness.window.close() }
        harness.navigation.show(.terminalCopiesOnSelect)
        #expect(harness.navigation.selectedTab == .shell)
        #expect(await Poll.until { harness.navigation.pendingFocus == nil }, "the switch took the focus request")
        try await Task.sleep(for: SnapshotRenderer.settleTime) // The focus lands on the next update.
        let before = harness.behavior.copiesOnSelect
        try await harness.press(.space)
        #expect(await Poll.until { harness.behavior.copiesOnSelect != before }, "Space flips the focused switch")
        #expect(harness.behavior.shiftReturnSendsNewline, "the other Shell switch is untouched")
    }

    /// Step 50 X3c: from Shell, Search Everywhere's "⌘V pastes images into AI agents" row opens General (its AI agents
    /// group) and focuses the switch; Space flips it.
    @Test func navigationOpensGeneralAndSpaceFlipsPasteImages() async throws {
        let harness = Harness(selectedTab: .shell)
        defer { harness.window.close() }
        harness.navigation.show(.terminalPastesImagesIntoAgents)
        #expect(harness.navigation.selectedTab == .general)
        #expect(await Poll.until { harness.navigation.pendingFocus == nil }, "the switch took the focus request")
        try await Task.sleep(for: SnapshotRenderer.settleTime) // The focus lands on the next update.
        #expect(harness.behavior.pastesImagesIntoAgents, "on by default")
        try await harness.press(.space)
        #expect(await Poll.until { !harness.behavior.pastesImagesIntoAgents }, "Space flips the focused switch")
        #expect(!harness.behavior.copiesOnSelect, "the Shell switches are untouched")
    }

    /// From Shell, the "Cursor shape" row opens Terminal and focuses the segmented control; → moves it to Bar.
    @Test func navigationOpensTerminalAndArrowsMoveTheCursorShape() async throws {
        let harness = Harness(selectedTab: .shell)
        defer { harness.window.close() }
        harness.navigation.show(.terminalCursorShape)
        #expect(harness.navigation.selectedTab == .terminal)
        #expect(await Poll.until { harness.navigation.pendingFocus == nil })
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(harness.terminal.cursorShape == .block)
        try await harness.press(.rightArrow)
        #expect(await Poll.until { harness.terminal.cursorShape == .bar }, "→ picks the next shape")
    }
}

/// The real Settings window content (tab bar and pane) over fakes, key and in front, as the Settings scene builds it.
@MainActor
private struct Harness {
    let navigation: SettingsNavigationViewModel
    let terminal: TerminalSettingsViewModel
    let behavior: TerminalBehaviorSettingsViewModel
    let window: NSWindow

    /// Time for SwiftUI to apply one key's change (as `SettingsControlKeyboardTests`).
    private static let keyGap: Duration = .milliseconds(200)

    init(selectedTab: SettingsTab = .general) {
        let store = FakeSettingsStore()
        let appearance = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        navigation = SettingsNavigationViewModel(selectedTab: selectedTab)
        terminal = TerminalSettingsViewModel(appearance: appearance, fontLister: FakeMonospacedFontLister())
        behavior = TerminalBehaviorSettingsViewModel(store: store)
        let view = SettingsView(
            general: GeneralSettingsViewModel(store: store),
            terminal: terminal,
            keymap: KeymapSettingsViewModel(store: store),
            navigation: navigation
        )
        .appTheme(appearance)
        .environment(TerminalEngineSettingsViewModel(store: store))
        .environment(behavior)
        let size = NSSize(
            width: Layout.settingsWindowWidth.base,
            height: Layout.settingsContentHeight.base
        )
        window = HostingWindowFactory.makeWindow(with: view, size: size, appearance: .aqua, appearsKey: true)
        window.makeKeyAndOrderFront(nil)
    }

    func press(_ key: KeyEquivalent) async throws {
        try window.sendEvent(RealKeyEvent.keyDown(for: Shortcut(key: key.character, modifiers: [])))
        try await Task.sleep(for: Self.keyGap)
    }
}
