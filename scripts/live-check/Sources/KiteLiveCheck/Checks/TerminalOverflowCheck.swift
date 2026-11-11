import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// Q: in-sync (Kite engine); "+" until 7 terminal pills; the window's `AXSize` set far below any minimum (the copy
/// clamps it to its own minimum width). Pass: no pill is cut by the strip's viewport (each pill frame is wholly
/// inside or wholly outside it), and the overflow button "<N> more tabs" (N = pills not shown) sits after the
/// viewport and before "+". Choosing the first item of its menu (AXPress) brings a pill that was hidden into the
/// viewport, whole. One PID-posted scroll-wheel event over the strip: afterwards it rests with no cut pill. The
/// trackpad swipe needs a person. Then the extra tabs are closed (their "Close Tab" action) and the window size put
/// back.
struct TerminalOverflowCheck: Check {
    let id = "Q"

    static let swipePart = """
    the trackpad swipe of the strip (coming to rest on pill edges): a gesture with phases and momentum cannot be \
    posted to the copy's PID like a wheel event, so a person swipes it
    """

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TerminalDriver(context: context)
        let strip = TerminalStrip(driver: driver)
        var savedSize: CGSize?
        return try await driver.session(cleanup: {
            await driver.logging("closing the extra tabs and widening the window") {
                try await strip.closeExtraTabs()
                if let savedSize {
                    try await driver.resize(driver.window(), to: savedSize)
                }
            }
        }, { verdict in
            try await driver.openKite([FixtureContents.inSyncRepo])
            while try driver.pills(in: driver.window()).count < Limits.overflowTabCount {
                try await driver.newTab()
            }
            let window = try driver.window()
            savedSize = TerminalAX.frame(of: window)?.size
            let narrow = try await driver.resize(window, to: CGSize(
                width: Limits.narrowestRequestWidth, height: savedSize?.height ?? 0
            ))
            verdict.note("7 tabs; window narrowed to \(Int(narrow.width)) pt wide")
            _ = await context.screenshot()
            strip.checkAtRest("narrowest window", &verdict)
            try await strip.chooseHiddenTab(&verdict)
            try await strip.scrollWheel(&verdict)
            verdict.person(Self.swipePart)
        })
    }
}
