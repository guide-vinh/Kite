import AppKit
import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// Brief 50 W3 item 1, the check: a fresh tab with a REAL shell (the system `sh`, temp HOME, no rc files, environment
/// built from scratch), focused in a key window, shows a solid cursor after its prompt, on both engines. This test
/// reads the caret as the screen gets it.
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct TerminalPromptCursorTests {
    private static let frame = NSRect(origin: .zero, size: KiteSessionTestSupport.viewSize)

    @Test func kiteShowsASolidCursorAfterTheFirstPrompt() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        defer { session.terminate() }
        let window = SettableKeyWindow(frame: Self.frame)
        defer {
            window.setKey(false) // stops the blink timer
            window.contentView = nil
        }
        let view = session.gridView
        window.contentView = view
        window.makeFirstResponder(view)
        try await KiteSessionTestSupport.startAndWait(session)
        let prompted = try await TerminalTestSupport.waitUntil {
            view.renderNextFrame()
            return view.cursor.column > 0
        }
        try #require(prompted, "the shell printed no prompt")
        let cursor = try #require(view.cursorDrawState)
        #expect(cursor.shape == .block)
        #expect(!cursor.isHollow)
        #expect(view.blink.isRunning)
        #expect(view.isCursorOverlaid && !view.cursorOverlay.isHidden, "the overlay shows the blinking cursor")
        let canvas = try RenderTestSupport.draw(
            view.drawnRows, columns: session.engine.gridSize.columns, renderer: view.renderer, cursor: cursor
        )
        let cell = view.renderer.cellRect(row: cursor.position.row, column: cursor.position.column)
        let cursorColor = view.renderer.colors.cursor
        #expect(KiteCursorProbe.shape(in: canvas, cell: cell) { $0 == cursorColor } == .block)
    }
}
