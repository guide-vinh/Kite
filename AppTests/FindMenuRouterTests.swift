import AppKit
import CoreKit
@testable import Kite
import os
@testable import TerminalKit
@testable import TerminalUI
import Testing

/// The Edit menu's find items for a focused Kite terminal (brief T12w A): `FindMenuRouter` in a plain window (the
/// test adds AppKit views to it; see `PlainWindowFactory`) with a real `KiteTerminalSession` view (no shell is
/// started) inside the real `TerminalHostContainerView`, whose focus report is what
/// `TerminalTabsViewModel.isTerminalFocused` follows. The editor path is covered by the unchanged
/// `TextFinderCommandTests` and `FileAndFindMenuTests`.
@MainActor
final class FindMenuRouterTests {
    private enum Constants {
        static let frame = NSRect(x: 0, y: 0, width: 480, height: 240)
        static let focusTimeout: Duration = .seconds(2)
    }

    private static let findActions: [NSTextFinder.Action] = [
        .showFindInterface, .nextMatch, .previousMatch, .setSearchString,
    ]

    private let window: NSWindow
    private let container = TerminalHostContainerView(frame: Constants.frame)
    private let session: KiteTerminalSession
    private let grid: TerminalGridView
    /// The container's last focus report (what the terminal panel's `isTerminalFocused` is set from).
    private var terminalFocused = false

    init() throws {
        let configuration = TerminalConfiguration(
            workingDirectory: FileManager.default.temporaryDirectory,
            shellEnvironment: ShellEnvironment(shell: nil, variables: [:], source: .loginShell),
            fontName: "Menlo",
            fontSize: 13
        )
        session = KiteTerminalSession(
            configuration: configuration, options: .default,
            logger: Logger(subsystem: "kite.tests", category: "FindMenuRouterTests"),
            locale: Locale(identifier: "en_US")
        )
        grid = try #require(session.view as? TerminalGridView)
        window = PlainWindowFactory.makeWindow(size: Constants.frame.size)
        try #require(window.contentView).addSubview(container)
        container.onFocusChange = { [weak self] focused in
            self?.terminalFocused = focused
        }
    }

    private func focusTerminal() async throws {
        window.makeKeyAndOrderFront(nil)
        container.update(hostedView: grid, isSelected: true)
        try #require(window.firstResponder === grid)
        let focused = await waitUntil(timeout: Constants.focusTimeout) { self.terminalFocused }
        try #require(focused)
    }

    private func isEnabled(_ action: NSTextFinder.Action) -> Bool {
        FindMenuRouter.isEnabled(action, hasEditorDocument: false, terminalFocused: terminalFocused, window: window)
    }

    @Test func focusedTerminalEnablesTheFindItemsAndFindShowsItsBar() async throws {
        defer { window.close() }
        try await focusTerminal()
        for action in Self.findActions {
            #expect(isEnabled(action), "\(action.rawValue)")
        }
        #expect(grid.find?.isShown != true)

        #expect(FindMenuRouter.perform(.showFindInterface, terminalFocused: terminalFocused, window: window))

        #expect(grid.find?.isShown == true)
    }

    /// With the find field focused (its field editor is first responder) the terminal still counts as focused and
    /// Find stays enabled; Find Next is not performed while the query is empty, and is once there is a query.
    @Test func findNextWaitsForAQueryFromTheFocusedField() async throws {
        defer { window.close() }
        try await focusTerminal()
        #expect(FindMenuRouter.perform(.showFindInterface, terminalFocused: terminalFocused, window: window))
        let controller = try #require(grid.find)
        let fieldEditor = try #require(controller.bar.searchField.currentEditor())
        #expect(window.firstResponder === fieldEditor)
        #expect(await waitUntil(timeout: Constants.focusTimeout) { self.terminalFocused })
        #expect(isEnabled(.showFindInterface))
        #expect(isEnabled(.nextMatch))

        #expect(!FindMenuRouter.perform(.nextMatch, terminalFocused: terminalFocused, window: window))
        #expect(!FindMenuRouter.perform(.previousMatch, terminalFocused: terminalFocused, window: window))

        grid.findQueryDidChange("needle")
        #expect(FindMenuRouter.perform(.nextMatch, terminalFocused: terminalFocused, window: window))
    }

    /// Use Selection for Find is enabled for the focused terminal but does nothing without a selection.
    @Test func useSelectionWithoutASelectionDoesNothing() async throws {
        defer { window.close() }
        try await focusTerminal()
        #expect(isEnabled(.setSearchString))
        #expect(!FindMenuRouter.perform(.setSearchString, terminalFocused: terminalFocused, window: window))
        #expect(grid.find == nil)
    }

    @Test func noDocumentAndNoFocusedTerminalDisablesAllFour() async throws {
        defer { window.close() }
        try await focusTerminal()
        for action in Self.findActions {
            let enabled = FindMenuRouter.isEnabled(
                action, hasEditorDocument: false, terminalFocused: false, window: window
            )
            #expect(!enabled, "\(action.rawValue)")
        }
        for action in Self.findActions {
            let enabled = FindMenuRouter.isEnabled(
                action, hasEditorDocument: false, terminalFocused: false, window: nil
            )
            #expect(!enabled, "\(action.rawValue)")
        }
    }

    /// A focused terminal flag without a text-finder target in the responder chain enables nothing.
    @Test func focusWithoutATargetEnablesNothing() {
        defer { window.close() }
        window.makeFirstResponder(nil)
        for action in Self.findActions {
            let enabled = FindMenuRouter.isEnabled(
                action, hasEditorDocument: false, terminalFocused: true, window: window
            )
            #expect(!enabled, "\(action.rawValue)")
        }
        #expect(!FindMenuRouter.perform(.showFindInterface, terminalFocused: true, window: window))
    }

    /// The editor's rule is unchanged: an open document enables all four, whatever has focus.
    @Test(arguments: [true, false])
    func anOpenDocumentEnablesAllFour(terminalFocused: Bool) {
        defer { window.close() }
        for action in Self.findActions {
            let enabled = FindMenuRouter.isEnabled(
                action, hasEditorDocument: true, terminalFocused: terminalFocused, window: nil
            )
            #expect(enabled, "\(action.rawValue)")
        }
    }

    /// The editor path performs as before (no validation step): the action reaches the first responder.
    @Test func editorPathPerformsWithoutValidation() throws {
        defer { window.close() }
        let recorder = TextFinderActionRecorder(frame: Constants.frame)
        try #require(window.contentView).addSubview(recorder)
        #expect(window.makeFirstResponder(recorder))
        #expect(FindMenuRouter.perform(.nextMatch, terminalFocused: false, window: window))
        #expect(recorder.receivedTags == [NSTextFinder.Action.nextMatch.rawValue])
    }
}
