import CoreGraphics
import Foundation
import UX1CheckCore

/// L1 (UX1-01, 04): in-window switch time, first-click switches, kept tree scroll offset and selection.
@MainActor
enum L1SwitchCheck {
    static func run(_ live: Live, _ log: SubLog) throws {
        let a = FixturePlan.projectA
        let b = FixturePlan.projectB
        try showProject(a, live)
        let treeRow = FixturePlan.treeFileName(Limits.smallRepoTreeFiles / 2)
        let folder = try live.row(FixturePlan.treeFolder)
        try live.click(folder.frame) // selects the folder row
        live.pause(Timing.shortSettle)
        if (try? live.row(treeRow)) == nil { // try?: not listed yet means "collapsed", expand it
            try live.key(.rightArrow)
        }
        live.pause(Timing.settle)
        try live.input.scroll(at: live.centre(folder.frame), lines: Limits.treeScrollLines)
        live.pause(Timing.settle)
        let picked = try live.row(treeRow)
        try live.click(picked.frame)
        live.pause(Timing.settle)
        let before = try live.row(treeRow)
        let scrollBefore = UIFinders.verticalScrollValue(before.snapshot.nodes, around: before.index)
        live.shoot("L1-before", into: log)

        var toB: [TimedSample] = []
        var toA: [TimedSample] = []
        for _ in 0 ..< Limits.switchesPerDirection {
            try toB.append(timedSwitch(to: b, live))
            try toA.append(timedSwitch(to: a, live))
        }
        log.add(PassRules.latency("L1a", what: "\(a) → \(b)", timed: toB))
        log.add(PassRules.latency("L1b", what: "\(b) → \(a)", timed: toA))
        let after = try live.row(treeRow)
        let scrollAfter = UIFinders.verticalScrollValue(after.snapshot.nodes, around: after.index)
        log.add(PassRules.kept(
            "L1c",
            what: "tree scroll offset of \(a)",
            before: scrollBefore,
            after: scrollAfter,
            tolerance: Limits.scrollTolerance
        ))
        log.add(PassRules.expect(
            "L1d",
            after.node.selected == true,
            "selected tree row \(treeRow) after the switches: selected=\(after.node.selected.map(String.init) ?? "unreadable")"
        ))
        live.shoot("L1-after", into: log)
        log.add(.needs("L1e", CheckCatalog.flickerNeed))
    }

    static func showProject(_ project: String, _ live: Live) throws {
        guard !live.ax.mainTitle.contains(project) else { return }
        try live.click(live.tile(project))
        guard live.waitShown(project)
        else { throw Blocked(description: "\(project) did not show after its tile click") }
        live.pause(Timing.settle)
    }

    /// One click on the target's tile, timed to the window title naming it; nil when it did not switch (no retry).
    static func timedSwitch(to project: String, _ live: Live) throws -> TimedSample {
        let tile = try live.tile(project)
        try live.input.move(to: live.centre(tile))
        live.pause(Timing.sweepStep)
        let sample = try live.timedClick(at: live.centre(tile)) { live.ax.mainTitle.contains(project) }
        if sample.millis == nil, !live.waitShown(project, timeout: Timing.resultTimeout) {
            throw Blocked(description: "the switch to \(project) did not happen; later switches would not be one-click")
        }
        live.pause(Timing.settle)
        return sample
    }
}
