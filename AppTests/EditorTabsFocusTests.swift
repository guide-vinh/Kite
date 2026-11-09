import AppKit
import EditorKit
import Foundation
@testable import Kite
import Testing

/// Editor focus per tab and what it routes: ⌘W closes the active editor tab and reads Close Tab (the terminal, when it
/// has the keyboard, takes it first), Show Next / Previous
/// Tab only while the editor has focus, and the tab that gets shown takes keyboard focus.
@MainActor
struct EditorTabsFocusTests {
    private typealias Fixture = EditorTabsFixture

    private func route(_ tabs: EditorTabsViewModel, terminalFocused: Bool = false) -> CloseCommandRouter.Route {
        CloseCommandRouter.route(
            terminalFocused: terminalFocused,
            hasTerminalTabs: true,
            editorFocused: tabs.isEditorFocused,
            hasEditorTab: tabs.activeTab != nil,
            isProjectWindowFront: true,
            hasWindow: true
        )
    }

    @Test func focusedActiveEditorRoutesCommandWToTheTabWithTheCloseTabLabel() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift"])
        #expect(route(fixture.tabs) == .closeEditorTab, "the active tab closes even with the keyboard elsewhere")
        #expect(!fixture.tabs.isEditorFocused)

        try fixture.tabs.updateEditorFocus(tabID: fixture.tab("b.swift").id, isFocused: true)

        #expect(fixture.tabs.isEditorFocused)
        #expect(route(fixture.tabs) == .closeEditorTab)
        #expect(route(fixture.tabs).closesTab, "the ⌘W item reads Close Tab")
        #expect(!CloseCommandRouter.Route.closeWindow.closesTab)
        #expect(route(fixture.tabs, terminalFocused: true) == .closeTerminalTab, "the terminal still comes first")
    }

    /// The terminal taking focus makes the editor report `false`: ⌘W goes to the terminal, and with the keyboard
    /// outside both to the active tab (DECISIONS 2026-11-09).
    @Test func editorLosingFocusRoutesCommandWAwayFromTheTab() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift"])
        let id = try fixture.tab("a.swift").id
        fixture.tabs.updateEditorFocus(tabID: id, isFocused: true)
        fixture.tabs.updateEditorFocus(tabID: id, isFocused: false)
        #expect(!fixture.tabs.isEditorFocused)
        #expect(route(fixture.tabs, terminalFocused: true) == .closeTerminalTab)
        #expect(route(fixture.tabs) == .closeEditorTab)
    }

    /// Switching tabs rebuilds the editor: the old editor's late "lost focus" must not clear the new one's focus.
    @Test func lateFocusLossOfAnotherTabsEditorIsIgnored() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift"])
        let first = try fixture.tab("a.swift").id
        let second = try fixture.tab("b.swift").id
        fixture.tabs.updateEditorFocus(tabID: second, isFocused: true)
        fixture.tabs.updateEditorFocus(tabID: first, isFocused: false)
        #expect(fixture.tabs.isEditorFocused)
    }

    /// Focus reported by a tab that is no longer the active one does not count (⌘W must not close the wrong tab).
    @Test func focusOfAnInactiveTabDoesNotCount() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift"])
        try fixture.tabs.updateEditorFocus(tabID: fixture.tab("a.swift").id, isFocused: true)
        #expect(fixture.active == "b.swift")
        #expect(!fixture.tabs.isEditorFocused)
    }

    @Test func clickingATabActivatesItAndFocusesItsEditor() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift"])
        let first = try fixture.tab("a.swift")
        await fixture.tabs.selectFromStrip(first.id)
        #expect(fixture.active == "a.swift")
        #expect(first.editor.document?.buffer.isFocusRequested == true)
    }

    @Test func switchingTabsByKeyboardFocusesTheShownEditor() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift"])
        await fixture.tabs.selectNextTab()
        #expect(fixture.active == "a.swift")
        #expect(try fixture.tab("a.swift").editor.document?.buffer.isFocusRequested == true)
    }

    @Test func closingTheActiveTabWithCommandWFocusesTheNextOne() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift", "c.swift"])
        try await fixture.tabs.activate(fixture.tab("b.swift").id)
        #expect(await fixture.tabs.closeActive())
        #expect(fixture.active == "c.swift")
        #expect(try fixture.tab("c.swift").editor.document?.buffer.isFocusRequested == true)
    }

    @Test func closingFromOutsideTheEditorLeavesTheKeyboardWhereItIs() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift", "c.swift"])
        let next = try fixture.tab("c.swift")
        try await fixture.tabs.activate(fixture.tab("b.swift").id)
        #expect(next.editor.document?.buffer.isFocusRequested != true)
        #expect(await fixture.tabs.closeActive(focusingNext: false))
        #expect(fixture.active == "c.swift")
        #expect(next.editor.document?.buffer.isFocusRequested != true)
    }

    // MARK: Show Next / Previous Tab enablement

    @Test(arguments: [
        (false, 0, false), (false, 1, false), (false, 3, false),
        (true, 0, false), (true, 1, false), (true, 2, true), (true, 5, true),
    ])
    func switchingIsEnabledOnlyWithEditorFocusAndAnotherTab(focused: Bool, count: Int, expected: Bool) {
        #expect(EditorTabSwitchRouter.isEnabled(editorFocused: focused, tabCount: count) == expected)
    }

    /// ⌃Tab / ⌃⇧Tab handled by the focused editor: the keys come from the keymap and switch tabs.
    @Test(arguments: KeymapPreset.allCases)
    func editorKeyCommandsUseTheKeymapAndSwitchTabs(preset: KeymapPreset) async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift", "c.swift"])
        let keymap = ShortcutRegistry.keymap(for: preset)
        let commands = EditorTabKeyCommands.commands(for: fixture.tabs, keymap: keymap)
        let next = try #require(keymap.shortcut(for: .selectNextTabAlternate))
        let previous = try #require(keymap.shortcut(for: .selectPreviousTabAlternate))
        #expect(commands.map(\.key) == [next.key, previous.key])
        #expect(commands.map(\.modifiers) == [[.control], [.control, .shift]])

        commands[0].action()
        #expect(await waitUntil { fixture.active == "a.swift" }, "next after the last wraps to the first")
        commands[1].action()
        #expect(await waitUntil { fixture.active == "c.swift" })
    }
}
