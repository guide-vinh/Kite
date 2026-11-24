import CoreGraphics
import Foundation
import UX1CheckCore

/// S2: L13 (UX1-04, the target window takes the source's frame) and L1's timing across two windows.
@MainActor
enum TwoWindowCheck {
    static func run(_ live: Live, l1: SubLog, l13: SubLog) throws {
        let left = FixturePlan.windowOne
        let right = FixturePlan.windowTwo
        guard live.waitFor(Timing.projectOpenTimeout, { live.ax.windows.count >= 2 }) != nil else {
            throw Blocked(description: "the launch argument projects.openTarget = newWindow did not give two windows "
                + "(\(live.ax.windows.count) window)")
        }
        try L1SwitchCheck.showProject(left, live)
        guard let leftFrame = live.ax.windowFrame(titled: left),
              let rightWindow = live.ax.windows.first(where: { (AXReader.string($0, "AXTitle") ?? "").contains(right) })
        else { throw Blocked(description: "window frames not readable") }
        let smaller = CGSize(width: leftFrame.width - Limits.resizeDelta, height: leftFrame.height - Limits.resizeDelta)
        guard live.ax.setSize(rightWindow, smaller)
        else { throw Blocked(description: "AX could not resize \(right)'s window") }
        live.pause(Timing.settle)
        live.shoot("L13-before", into: l13)
        let millis = try L1SwitchCheck.timedSwitch(to: right, live).millis
        let after = live.ax.windowFrame(titled: right)
        let same = after.map { abs($0.width - leftFrame.width) <= Limits.frameTolerance
            && abs($0.height - leftFrame.height) <= Limits.frameTolerance
            && abs($0.minX - leftFrame.minX) <= Limits.frameTolerance
            && abs($0.minY - leftFrame.minY) <= Limits.frameTolerance
        } ?? false
        l13.add(PassRules.expect(
            "L13a",
            same,
            "\(right)'s window after the switch: \(describe(after)), source "
                + "\(describe(leftFrame))" + (millis.map { String(format: "; switched in %.1f ms", $0) } ?? "")
        ))
        live.shoot("L13-after", into: l13)
        l13.add(.needs("L13b", CheckCatalog.spec("L13")?.needs.first ?? "a person"))

        var toRight: [TimedSample] = []
        var toLeft: [TimedSample] = []
        for _ in 0 ..< Limits.switchesPerDirection {
            try toLeft.append(L1SwitchCheck.timedSwitch(to: left, live))
            try toRight.append(L1SwitchCheck.timedSwitch(to: right, live))
        }
        l1.add(PassRules.latency("L1f", what: "two windows, \(right) → \(left)", timed: toLeft))
        l1.add(PassRules.latency("L1g", what: "two windows, \(left) → \(right)", timed: toRight))
    }

    static func describe(_ frame: CGRect?) -> String {
        frame.map { String(format: "(%.0f,%.0f %.0fx%.0f)", $0.minX, $0.minY, $0.width, $0.height) } ?? "unreadable"
    }
}
