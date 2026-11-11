import AppKit
import ApplicationServices
import Foundation
import LiveCheckCore

/// 42.7: in-sync (Kite engine); the window moved to the top of the screen's visible frame and made as tall as it
/// (`AXPosition`, `AXSize`). The main / bottom
/// split's splitter (`AXSplitter`, horizontal) gets `AXValue` 0 — moving the divider as far up as it goes, as a drag
/// to the top would; NSSplitView applies the app's own limits (`WorkspaceSplitCoordinator`). Pass: the terminal
/// panel is taller than the old 600 pt and the main area stopped at its minimum (144 pt at Medium, plus the
/// gutters' slack). If the splitter's value cannot be set, the drag needs a person (the gate has no drag). The
/// divider position and the window size are put back.
struct TerminalDividerCheck: Check {
    let id = "42.7"

    static let dragPart = """
    dragging the divider: the splitter's AXValue could not be set, and InputGate posts no mouse drags, so a person \
    drags it (or the Lead adds a PID-posted drag to InputGate)
    """

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TerminalDriver(context: context)
        var saved: (frame: CGRect, divider: NSNumber?)?
        return try await driver.session(cleanup: {
            guard let saved else { return }
            await driver.logging("putting the divider and the window size back") {
                let window = try driver.window()
                if let divider = saved.divider, let splitter = driver.mainBottomSplit(in: window)?.splitter {
                    try context.gate.setAttribute(kAXValueAttribute, to: divider, on: splitter)
                }
                try await driver.move(window, to: saved.frame.origin)
                try await driver.resize(window, to: saved.frame.size)
            }
        }, { verdict in
            try await driver.openKite([FixtureContents.inSyncRepo])
            let window = try driver.window()
            guard let frame = TerminalAX.frame(of: window), let display = NSScreen.screens.first else {
                throw V1CheckError.notFound("the window's frame or the screen")
            }
            let screen = display.visibleFrame
            guard let split = driver.mainBottomSplit(in: window) else {
                throw V1CheckError.notFound("the main / bottom split (AXSplitGroup with a horizontal AXSplitter)")
            }
            saved = (frame, split.splitter.attribute(kAXValueAttribute) as? NSNumber)
            // AX coordinates have their origin at the top-left of the first screen; AppKit's at its bottom-left.
            try await driver.move(window, to: CGPoint(x: frame.minX, y: display.frame.maxY - screen.maxY))
            let tall = try await driver.resize(window, to: CGSize(width: frame.width, height: screen.height))
            verdict
                .note("window \(Int(tall.width))×\(Int(tall.height)) pt (screen visible height \(Int(screen.height)))")
            do {
                try context.gate.setAttribute(kAXValueAttribute, to: NSNumber(value: 0), on: split.splitter)
            } catch InputGateError.accessibilityFailed {
                verdict.person(Self.dragPart)
                return
            }
            try await Waiter.pause(Timing.stripSettle)
            _ = await context.screenshot()
            measure(driver, window, &verdict)
        })
    }

    private func measure(_ driver: TerminalDriver, _ window: AXElement, _ verdict: inout TerminalVerdict) {
        guard let split = driver.mainBottomSplit(in: window), let main = TerminalAX.frame(of: split.main),
              let bottom = TerminalAX.frame(of: split.bottom)
        else {
            verdict.require(false, "the main and bottom panes after the move", seen: "not found")
            return
        }
        verdict.require(
            TerminalGeometry.dividerStoppedAtMinimum(
                bottomHeight: bottom.height, mainHeight: main.height,
                oldMaximum: Limits.oldBottomPanelMaximum, mainMinimum: Limits.mainAreaMinHeightMedium,
                slack: Limits.mainAreaStopSlack
            ),
            "the divider passes the old 600 pt and stops above the editor's minimum",
            seen: "terminal panel \(Int(bottom.height)) pt, main area \(Int(main.height)) pt"
        )
    }
}
