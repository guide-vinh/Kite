import AppKit
import Testing

/// The snapshot windows' screen pin (step 41b, `SnapshotScreen`): a `KeyAppearanceWindow` taller than the visible
/// area is constrained to the reference height on every attached screen and when it is ordered front, so the find
/// shots keep the reference's size whatever displays, menu bar and Dock the machine has.
@MainActor
struct SnapshotScreenPinTests {
    /// Taller than any visible area: the default snapshot content (1440 × 900 pt) plus the title bar.
    static let tallFrame = NSRect(x: 0, y: 0, width: 1440, height: 932)

    private static func window() -> KeyAppearanceWindow {
        let window = KeyAppearanceWindow(
            contentRect: NSRect(origin: .zero, size: NSSize(width: 1440, height: 900)),
            styleMask: [.titled, .resizable], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none
        return window
    }

    @Test func aTallFrameGetsTheReferenceHeightOnEveryScreen() {
        let window = Self.window()
        for screen in NSScreen.screens {
            let frame = window.constrainFrameRect(Self.tallFrame, to: screen)
            #expect(frame == SnapshotScreen.visibleFrame.intersection(frame), "\(screen.frame)")
            #expect(frame.height == SnapshotScreen.visibleFrame.height, "\(screen.frame)")
            #expect(frame.width == Self.tallFrame.width, "\(screen.frame)")
        }
    }

    @Test func orderingFrontConstrainsToTheReferenceHeight() {
        let window = Self.window()
        defer { window.close() }
        window.orderFront(nil)
        #expect(window.frame.height == SnapshotScreen.visibleFrame.height)
    }

    @Test func aShortFrameKeepsItsSize() {
        let short = NSRect(x: 0, y: 0, width: 640, height: 400)
        let frame = SnapshotScreen.constrain(short)
        #expect(frame.size == short.size)
        #expect(SnapshotScreen.visibleFrame.contains(frame))
    }
}
