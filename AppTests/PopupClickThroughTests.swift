import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Clicks outside a popup card in the real project window (UX1-05, UX1-06); the mouse-down goes through
/// `NSApp.sendEvent` (the path the app's local event monitors see, as AppKit delivers a real click): outside the
/// anchored branch popup one click closes it and reaches the view under it (the terminal, a terminal pill); on the
/// branch button or the card it does not reach anything else; once a modal card is dismissed (also by Esc), its scrim
/// no longer takes a click while the card fades out.
@MainActor
@Suite(.serialized)
struct PopupClickThroughTests {
    /// A terminal view that records the mouse-downs it gets and takes the keyboard on one, as SwiftTerm's view does.
    /// It accepts the first mouse: the test app is never active, so AppKit treats every click as the one that would
    /// activate the window (in the app the window is key while a popup shows); SwiftTerm's view does not.
    private final class RecordingTerminalView: NSView {
        private(set) var mouseDowns = 0

        override var acceptsFirstResponder: Bool {
            true
        }

        override func acceptsFirstMouse(for _: NSEvent?) -> Bool {
            true
        }

        override func mouseDown(with _: NSEvent) {
            mouseDowns += 1
            window?.makeFirstResponder(self)
        }
    }

    /// How long the synthetic mouse button stays down.
    private static let pressDuration: TimeInterval = 0.05
    /// From a view's edge to the point clicked in it.
    private static let edgeInset: CGFloat = 20

    private func shot(terminal view: NSView) async throws -> BranchSnapshotWindow {
        var options = BranchSnapshotWindow.Options()
        options.sessions = SnapshotSessions.threeTabTitles.enumerated().map { index, title in
            FakeTerminalSession(title: title, view: index == 0 ? view : NSView())
        }
        let shot = try #require(await BranchSnapshotWindow(options))
        shot.window.orderFront(nil)
        await SnapshotSessions.openTabs(SnapshotSessions.threeTabTitles.count, in: shot.workspace.terminal)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        return shot
    }

    /// One click at window point `point`: its mouse-up is queued first (it ends the tracking loop a mouse-down may
    /// start, as `TopRowHarness.click`), then the mouse-down goes through `NSApp.sendEvent`; then a settle.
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

    /// Opens the branch popup and waits, bounded, until its card is on screen and settled (a person sees it before
    /// clicking outside it; in the loaded full run the card can come several frames after `present()`).
    private func openSettled(_ shot: BranchSnapshotWindow) async throws {
        await shot.open()
        let root = try #require(shot.window.contentView)
        let settled = await Poll.until(timeout: .seconds(3)) {
            PopupSettledProbe.hasCard(under: root) && PopupSettledProbe.isSettled(under: root)
        }
        #expect(settled, "the popup's card is on screen")
    }

    /// The frame of the selected tab's terminal host in window coordinates.
    private func terminalFrame(_ view: NSView) throws -> NSRect {
        let host = try #require(view.superview)
        return host.convert(host.bounds, to: nil)
    }

    /// A point just inside the leading edge of the first terminal pill, in window coordinates (bottom-left origin): the
    /// header sits on the terminal surface right above the terminal's padded content (`TerminalTabContentView`).
    private func firstPillPoint(above terminal: NSRect) -> NSPoint {
        let headerBottom = terminal.maxY + Layout.terminalContentVerticalPadding
        let panelLeading = terminal.minX - Layout.terminalContentHorizontalPadding
        return NSPoint(
            x: panelLeading + Layout.terminalHeaderLeadingInset.base + Layout.terminalTabMinWidth.base / 4,
            y: headerBottom + Layout.terminalHeaderHeight.base / 2
        )
    }

    /// What the window's real hit test (from its frame view) returns at window point `point`.
    private func hit(at point: NSPoint, in window: NSWindow) -> NSView? {
        let frameView = window.contentView?.superview ?? window.contentView
        return frameView?.hitTest(frameView?.superview?.convert(point, from: nil) ?? point)
    }

    /// The window point of the branch button's centre (its frame is from the window's top-leading corner).
    private func branchButtonCentre(_ shot: BranchSnapshotWindow) throws -> NSPoint {
        let frame = try #require(shot.popup.buttonFrame)
        let height = try #require(shot.window.contentView?.bounds.height)
        return NSPoint(x: frame.midX, y: height - frame.midY)
    }

    @Test func oneClickOnTheTerminalClosesTheBranchPopupAndReachesTheTerminal() async throws {
        let terminal = RecordingTerminalView()
        let shot = try await shot(terminal: terminal)
        try await openSettled(shot)
        #expect(shot.popup.isPresented)
        let frame = try terminalFrame(terminal)
        try await click(at: NSPoint(x: frame.midX, y: frame.midY), in: shot.window)
        #expect(!shot.popup.isPresented, "the click closed the popup")
        #expect(terminal.mouseDowns == 1, "the same click reached the terminal")
        // Polled: in the full run the window may still be settling focus from the tabs opened in `shot`.
        #expect(await Poll.until(timeout: .seconds(1)) { shot.window.firstResponder === terminal })
        await shot.close()
    }

    /// The pill itself: one click closes the popup and is not taken by the scrim (the window's hit test there is the
    /// pill's hosting view). That the pill then selects is not observable here: in the never-active test app a single
    /// synthetic click does not fire a pill's tap gesture at all (report 43-peer-1); live check L4.
    @Test func oneClickOnATerminalPillClosesTheBranchPopupAndIsNotTakenByTheScrim() async throws {
        let terminal = RecordingTerminalView()
        let shot = try await shot(terminal: terminal)
        let point = try firstPillPoint(above: terminalFrame(terminal))
        try await openSettled(shot)
        let scrim = try #require(TopRowHarness.firstView(of: QuickOpenScrimView.self, in: shot.window))
        #expect(hit(at: point, in: shot.window) !== scrim)
        try await click(at: point, in: shot.window)
        #expect(!shot.popup.isPresented, "the click closed the popup")
        let pillHit = try #require(hit(at: point, in: shot.window))
        #expect(terminal.isDescendant(of: pillHit), "the terminal panel's hosting view gets it: \(pillHit)")
        await shot.close()
    }

    @Test func aClickOnTheBranchButtonOnlyClosesThePopup() async throws {
        let shot = try await shot(terminal: RecordingTerminalView())
        try await openSettled(shot)
        let button = try branchButtonCentre(shot)
        try await click(at: button, in: shot.window)
        #expect(!shot.popup.isPresented)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(!shot.popup.isPresented, "the button's own click did not open it again")
        await shot.close()
    }

    /// After the card's appear animation (a click during its first 160 ms closes it, with or without UX1-05: seen in
    /// this host; see the P3 report).
    @Test func aClickOnTheCardDoesNotCloseIt() async throws {
        let shot = try await shot(terminal: RecordingTerminalView())
        try await openSettled(shot)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let field = try #require(TopRowHarness.firstView(of: FocusOnAppearTextField.self, in: shot.window))
        let fieldFrame = field.convert(field.bounds, to: nil)
        try await click(at: NSPoint(x: fieldFrame.midX, y: fieldFrame.midY), in: shot.window)
        #expect(shot.popup.isPresented)
        await shot.close()
    }

    /// Esc on Quick Open (modal), then a click on the editor while the card still fades out: the scrim is still in
    /// the window but no longer hit, so the editor gets the click. (Whether the editor then places the caret is not
    /// observable in the never-active test app: a text view takes no first mouse; live check L4.)
    @Test func theScrimIsInertWhileTheDismissedCardFadesOut() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        harness.window.orderFront(nil)
        try await harness.presentQuickOpen()
        let editor = try #require(EditorTopProbe.textView(in: harness.window))
        let frame = try harness.editorFrame()
        // The text's bottom-trailing corner: not under the card (top centre), not on the gutter.
        let point = NSPoint(x: frame.maxX - Self.edgeInset, y: frame.minY + Self.edgeInset)
        harness.workspace.searchEverywhere.dismiss() // Esc.
        let scrim = try #require(harness.quickOpenScrim(), "the card is still fading out")
        let hit = try #require(harness.hit(at: point))
        #expect(hit !== scrim)
        #expect(hit === editor || hit.isDescendant(of: editor), "the click after Esc goes to the editor")
        await harness.close()
    }
}
