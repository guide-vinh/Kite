import AppKit
@testable import Kite
import Testing

/// UX1-08: after a close or a stage slides another tab or row under a still pointer, its hover is re-evaluated from
/// where the pointer is (a fake pointer here), so the next click closes or stages it instead of selecting it.
@MainActor
struct HoverRecheckViewTests {
    private static let pillFrame = NSRect(x: 100, y: 20, width: 120, height: 24)

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 100),
            styleMask: [.titled],
            backing: .buffered,
            defer: true
        )
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none
        return window
    }

    private func makeProbe(in window: NSWindow, pointer: NSPoint?) throws -> HoverRecheckView {
        let content = try #require(window.contentView)
        let probe = HoverRecheckView(frame: Self.pillFrame)
        probe.pointerInWindow = { _ in pointer }
        content.addSubview(probe)
        return probe
    }

    @Test func pointerOverTheViewIsInside() throws {
        let probe = try makeProbe(in: makeWindow(), pointer: NSPoint(x: 150, y: 30))
        #expect(probe.pointerIsInside() == true)
    }

    @Test func pointerElsewhereOrOverAnotherWindowIsOutside() throws {
        let window = makeWindow()
        #expect(try makeProbe(in: window, pointer: NSPoint(x: 50, y: 30)).pointerIsInside() == false)
        #expect(try makeProbe(in: window, pointer: nil).pointerIsInside() == false)
    }

    @Test func outsideAWindowThereIsNoAnswer() {
        let probe = HoverRecheckView(frame: Self.pillFrame)
        probe.pointerInWindow = { _ in NSPoint(x: 150, y: 30) }
        #expect(probe.pointerIsInside() == nil)
    }

    @Test func aClippedPartDoesNotCount() throws {
        let window = makeWindow()
        let content = try #require(window.contentView)
        let clip = NSView(frame: NSRect(x: 100, y: 20, width: 60, height: 24))
        clip.clipsToBounds = true
        content.addSubview(clip)
        let probe = HoverRecheckView(frame: NSRect(x: 0, y: 0, width: 120, height: 24)) // Half scrolled out of view.
        clip.addSubview(probe)
        probe.pointerInWindow = { _ in NSPoint(x: 190, y: 30) }
        #expect(probe.pointerIsInside() == false)
        probe.pointerInWindow = { _ in NSPoint(x: 130, y: 30) }
        #expect(probe.pointerIsInside() == true)
    }

    /// The pill closed before this one: this one slides left under the pointer, which does not move.
    @Test func contentThatSlidesUnderAStillPointerBecomesHovered() async throws {
        let window = makeWindow()
        let probe = try makeProbe(in: window, pointer: NSPoint(x: 60, y: 30))
        #expect(probe.pointerIsInside() == false)
        probe.setFrameOrigin(NSPoint(x: 0, y: 20))
        let result = await withCheckedContinuation { continuation in
            probe.onResult = { continuation.resume(returning: $0) }
            probe.recheck(after: .zero)
        }
        #expect(result)
    }

    @Test func contentThatSlidesAwayIsNoLongerHovered() async throws {
        let window = makeWindow()
        let probe = try makeProbe(in: window, pointer: NSPoint(x: 150, y: 30))
        probe.setFrameOrigin(NSPoint(x: 260, y: 20))
        let result = await withCheckedContinuation { continuation in
            probe.onResult = { continuation.resume(returning: $0) }
            probe.recheck(after: .zero)
        }
        #expect(!result)
    }

    /// Review B-m5: a recheck that says "inside" watches for the exit AppKit would not report to SwiftUI, and the exit
    /// clears the hover; a recheck that says "outside" leaves nothing behind.
    @Test func aHoverFoundByARecheckEndsOnTheNextExit() async throws {
        let window = makeWindow()
        let probe = try makeProbe(in: window, pointer: NSPoint(x: 150, y: 30))
        var results: [Bool] = []
        probe.onResult = { results.append($0) }
        probe.recheck(after: .zero)
        #expect(await Poll.until { results == [true] })
        #expect(probe.isWatchingForExit)
        let exit = try #require(NSEvent.enterExitEvent(
            with: .mouseExited, location: NSPoint(x: 390, y: 90), modifierFlags: [], timestamp: 0,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, trackingNumber: 0, userData: nil
        ))
        probe.mouseExited(with: exit)
        #expect(results == [true, false])
        #expect(!probe.isWatchingForExit)
        probe.pointerInWindow = { _ in NSPoint(x: 50, y: 30) }
        probe.recheck(after: .zero)
        #expect(await Poll.until { results == [true, false, false] })
        #expect(!probe.isWatchingForExit)
    }

    @Test func theViewTakesNoClick() {
        #expect(HoverRecheckView(frame: Self.pillFrame).hitTest(NSPoint(x: 150, y: 30)) == nil)
    }

    @Test func theTokenFollowsTheItemsNotTheirTitles() {
        #expect(HoverRecheckToken(["a", "b"]) == HoverRecheckToken(["a", "b"]))
        #expect(HoverRecheckToken(["a", "b"]) != HoverRecheckToken(["b"]))
        #expect(HoverRecheckToken(["a", "b"]) != HoverRecheckToken(["b", "a"]))
    }
}
