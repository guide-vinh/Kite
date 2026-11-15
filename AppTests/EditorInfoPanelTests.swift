import AppKit
@testable import Kite
import Testing

/// The editor's Info card in the real project window (UX1-11): clicks and keys go through `NSApp.sendEvent`, the
/// path the app's local event monitors see. The card shows in a panel that never takes key, so the editor keeps the
/// keyboard; one click in the editor closes it and goes on to the editor; a click on Info while open closes it for
/// good; Esc closes it.
@MainActor
@Suite(.serialized)
struct EditorInfoPanelTests {
    /// How long the synthetic mouse button stays down.
    private static let pressDuration: TimeInterval = 0.05

    private struct Setup {
        let harness: TopRowHarness
        let editor: NSTextView
        let info: NSPoint
    }

    private func setUp() async throws -> Setup {
        let harness = try await TopRowHarness.make(opensFile: true)
        let window = harness.window
        window.orderFront(nil)
        let editor = try #require(EditorTopProbe.textView(in: window))
        window.makeFirstResponder(editor)
        let anchor = try #require(TopRowHarness.firstView(of: ClickPanelAnchorView.self, in: window), "Info shows")
        let frame = anchor.convert(anchor.bounds, to: nil)
        return Setup(harness: harness, editor: editor, info: NSPoint(x: frame.midX, y: frame.midY))
    }

    private var cards: [NSWindow] {
        NSApp.windows.filter { window in
            window.isVisible && (window.identifier == ClickPanelPresenter.panelIdentifier
                || window.className.localizedCaseInsensitiveContains("popover")) // Also an `NSPopover` card.
        }
    }

    /// One click (as `PopupClickThroughTests.click`): the mouse-up queued first, the mouse-down through
    /// `NSApp.sendEvent`, then a settle.
    private func click(at point: NSPoint, in window: NSWindow) async throws {
        let pressed = ProcessInfo.processInfo.systemUptime
        for type in [NSEvent.EventType.leftMouseUp, .leftMouseDown] {
            let event = try #require(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [],
                timestamp: type == .leftMouseUp ? pressed + Self.pressDuration : pressed,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
                pressure: type == .leftMouseDown ? 1 : 0
            ))
            if type == .leftMouseUp {
                window.postEvent(event, atStart: false)
            } else {
                NSApp.sendEvent(event)
            }
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
    }

    private func pressEscape(in window: NSWindow) async throws {
        let escape = "\u{1b}"
        let event = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, characters: escape, charactersIgnoringModifiers: escape,
            isARepeat: false, keyCode: 0
        ))
        NSApp.sendEvent(event)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
    }

    private func open(_ setup: Setup) async throws -> NSWindow {
        try await click(at: setup.info, in: setup.harness.window)
        _ = await Poll.until(timeout: .seconds(2)) { !cards.isEmpty }
        return try #require(cards.first, "one click on Info shows the card")
    }

    @Test func theCardShowsWithoutTakingTheKeyboard() async throws {
        let setup = try await setUp()
        let card = try await open(setup)
        #expect(!card.canBecomeKey && !card.isKeyWindow)
        #expect(setup.harness.window.firstResponder === setup.editor, "the editor keeps the keyboard")
        #expect(card.frame.maxY <= setup.harness.window.convertToScreen(NSRect(origin: setup.info, size: .zero)).minY)
        await setup.harness.close()
    }

    /// One click in the editor closes the card and goes on to the editor: the panel's monitor lets the mouse-down
    /// through (`ClickPanelEventRoute`), and the window's hit test there is the editor's text view, not the card.
    /// (The caret itself is not observable in the never-active test app: a text view takes no first mouse; live L9.)
    @Test func oneClickInTheEditorClosesTheCardAndGoesToTheEditor() async throws {
        let setup = try await setUp()
        let card = try await open(setup)
        let frame = try setup.harness.editorFrame()
        let point = NSPoint(x: frame.midX, y: frame.midY)
        try await click(at: point, in: setup.harness.window)
        #expect(cards.isEmpty, "the click closed the card")
        #expect(!card.isVisible)
        let hit = try #require(setup.harness.hit(at: point))
        #expect(hit === setup.editor || hit.isDescendant(of: setup.editor))
        #expect(setup.harness.window.firstResponder === setup.editor)
        await setup.harness.close()
    }

    @Test func aClickOnInfoWhileOpenClosesItForGood() async throws {
        let setup = try await setUp()
        _ = try await open(setup)
        try await click(at: setup.info, in: setup.harness.window)
        #expect(cards.isEmpty)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(cards.isEmpty, "it did not open again")
        #expect(setup.harness.window.firstResponder === setup.editor)
        await setup.harness.close()
    }

    @Test func escapeClosesTheCard() async throws {
        let setup = try await setUp()
        _ = try await open(setup)
        try await pressEscape(in: setup.harness.window)
        #expect(cards.isEmpty)
        #expect(setup.harness.window.firstResponder === setup.editor)
        try await click(at: setup.info, in: setup.harness.window)
        #expect(await Poll.until(timeout: .seconds(2)) { !cards.isEmpty }, "Info opens it again with one click")
        await setup.harness.close()
    }
}
