import AppKit
import Foundation
@testable import Kite
import Testing

/// View > Bigger / Smaller / Actual Size for the key window's focus, in the hosted app (brief 42 B): the real menu
/// item of each zoom key, reached by a real key event through `NSApp.sendEvent` with each engine's real terminal view
/// first responder. The item's target is swapped for one that makes the calls `ViewCommands` makes
/// (`CodeFontZoomTarget(focusIn:)` of a workspace whose terminal or editor reports focus, on that workspace's settings
/// model), so the hosted app's own settings are untouched. With the terminal focused only the terminal size changes
/// and the terminal gets no bytes; with an editor focused only the editor size changes.
@MainActor
@Suite(.serialized) // One test switches the hosted app's preset (x1a2); the others read its keys meanwhile.
struct CodeFontZoomFocusTests {
    private static let root = URL(filePath: "/tmp/kite-zoom-focus", directoryHint: .isDirectory)
    private static let file = root.appending(path: "Notes.swift", directoryHint: .notDirectory)
    private static let step = Limits.codeFontZoomStep

    /// A workspace with its first terminal tab open (not focused yet).
    private func makeWorkspace(_ fixture: WorkspaceFixture) async throws -> WorkspaceViewModel {
        let workspace = fixture.makeWorkspace(project: Self.root)
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        try #require(workspace.terminal.selectedTabID != nil)
        return workspace
    }

    /// Sends `action`'s key of the hosted app's keymap as a real key event; the item runs `item` instead of its own
    /// target. Returns whether the item ran.
    private func send(
        _ action: ShortcutAction, through item: CodeFontZoomItemTarget, view: NSView? = nil
    ) async throws -> Bool {
        let shortcut = try #require(try await MainMenuProbe.appKeymap().shortcut(for: action))
        #expect(try await MainMenuProbe.items(for: shortcut).count == 1, "\(action)")
        let calls = item.calls
        let restore = try item.swap(into: MainMenuProbe.upToDateItem(for: shortcut))
        try NSApp.sendEvent(RealKeyEvent.keyDown(for: shortcut))
        restore()
        if let view {
            #expect(try !view.performKeyEquivalent(with: RealKeyEvent.keyDown(for: shortcut)), "\(action)")
        }
        return item.calls == calls + 1
    }

    /// On Kite classic (x1a2): its zoom keys have ⌘, so they stay on the items while a terminal has focus; JetBrains'
    /// ⌃⇧= / ⌃⇧- do not (FR-TERM-34, `TerminalControlKeyAuditTests`).
    @Test(arguments: TerminalEngineChoice.allCases)
    func terminalFocusedZoomsOnlyTheTerminalAndSendsNoBytes(engine: TerminalEngineChoice) async throws {
        let original = try await MainMenuProbe.usePreset(.kiteClassic)
        let biggerKey = try await MainMenuProbe.appKeymap().shortcut(for: .codeFontBigger)
        #expect(biggerKey?.modifiers.contains(.command) == true)
        let fixture = WorkspaceFixture()
        let workspace = try await makeWorkspace(fixture)
        let appearance = workspace.terminal.appearance
        let terminal = try HostedEngineTerminal(engine: engine)
        defer { terminal.window.close() }
        try workspace.terminal.updateFocus(tabID: #require(workspace.terminal.selectedTabID), isFocused: true)
        let focus: @MainActor () -> CodeFontZoomTarget = { CodeFontZoomTarget(focusIn: workspace) }
        #expect(focus() == .terminal)

        let bigger = CodeFontZoomItemTarget(.bigger, appearance: appearance, target: focus)
        #expect(try await send(.codeFontBigger, through: bigger, view: terminal.view))
        #expect(try await send(.codeFontBigger, through: bigger, view: terminal.view))
        #expect(appearance.terminalFontSize == Layout.terminalDefaultFontSize + 2 * Self.step)
        #expect(appearance.editorFontSize == Layout.editorDefaultFontSize)
        let smaller = CodeFontZoomItemTarget(.smaller, appearance: appearance, target: focus)
        #expect(try await send(.codeFontSmaller, through: smaller, view: terminal.view))
        #expect(appearance.terminalFontSize == Layout.terminalDefaultFontSize + Self.step)
        #expect(appearance.editorFontSize == Layout.editorDefaultFontSize)
        #expect(fixture.store.value(for: AppSettings.terminalFontSize) == Layout.terminalDefaultFontSize + Self.step)
        #expect(
            fixture.store.value(for: AppSettings.editorFontSize) == Layout.editorDefaultFontSize,
            "the editor size is stored unchanged, so it does not follow the terminal's at the next launch"
        )
        #expect(terminal.sentBytes.isEmpty, "\(engine) bytes: \(terminal.sentBytes)")
        workspace.close()
        try await MainMenuProbe.usePreset(original)
    }

    @Test func editorFocusedZoomsOnlyTheEditor() async throws {
        let fixture = WorkspaceFixture()
        fixture.textFiles.setText("one\n", at: Self.file, fingerprint: FakeTextFileService.fingerprint(1))
        let workspace = try await makeWorkspace(fixture)
        let appearance = workspace.terminal.appearance
        await workspace.editorTabs.open(Self.file, mode: .permanent)
        try workspace.editorTabs.updateEditorFocus(tabID: #require(workspace.editorTabs.activeTabID), isFocused: true)
        let focus: @MainActor () -> CodeFontZoomTarget = { CodeFontZoomTarget(focusIn: workspace) }
        #expect(focus() == .editor)

        let bigger = CodeFontZoomItemTarget(.bigger, appearance: appearance, target: focus)
        #expect(try await send(.codeFontBigger, through: bigger))
        #expect(appearance.editorFontSize == Layout.editorDefaultFontSize + Self.step)
        #expect(appearance.terminalFontSize == Layout.terminalDefaultFontSize)
        let reset = CodeFontZoomItemTarget(.actualSize, appearance: appearance, target: focus)
        appearance.terminalFontSize = Layout.terminalDefaultFontSize + 3 * Self.step
        #expect(try await send(.codeFontActualSize, through: reset))
        #expect(appearance.editorFontSize == Layout.editorDefaultFontSize)
        #expect(appearance.terminalFontSize == Layout.terminalDefaultFontSize + 3 * Self.step, "the terminal keeps its")
        workspace.close()
    }

    /// Neither focused (the Files list, a popup): both sizes, as before step 42; no workspace at all: both.
    @Test func noCodeFocusZoomsBoth() async throws {
        let fixture = WorkspaceFixture()
        let workspace = try await makeWorkspace(fixture)
        let appearance = workspace.terminal.appearance
        #expect(CodeFontZoomTarget(focusIn: nil) == .both)
        let focus: @MainActor () -> CodeFontZoomTarget = { CodeFontZoomTarget(focusIn: workspace) }
        #expect(focus() == .both)
        let bigger = CodeFontZoomItemTarget(.bigger, appearance: appearance, target: focus)
        #expect(try await send(.codeFontBigger, through: bigger))
        #expect(appearance.editorFontSize == Layout.editorDefaultFontSize + Self.step)
        #expect(appearance.terminalFontSize == Layout.terminalDefaultFontSize + Self.step)
        workspace.close()
    }
}
