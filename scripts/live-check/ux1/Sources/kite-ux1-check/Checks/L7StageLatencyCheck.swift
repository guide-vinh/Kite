import Foundation
import UX1CheckCore

/// L7 (UX1-09, 19): on the large fixture a Stage click moves the row at once; with a locked index it moves back and
/// the error shows; Find in Files shows "Searching…" with the keystroke.
@MainActor
enum L7StageLatencyCheck {
    static func run(_ live: Live, _ log: SubLog) throws {
        let repo = FixturePlan.large
        try L1SwitchCheck.showProject(repo, live)
        try live.menu(UILabels.Menu.changesToolWindow)
        live.pause(Timing.settle)
        let first = "item-0.txt"
        guard live.waitFor(Timing.projectOpenTimeout, { live.section(of: first) == UILabels.changesSection }) != nil
        else {
            throw Blocked(description: "\(first) is not listed under \(UILabels.changesSection) in the large fixture")
        }
        let sample = try stage(first, live)
        let what = "Stage on one row of \(Limits.largeRepoFiles) files / \(Limits.largeRepoChanged) changed"
        log.add(PassRules.latency("L7a", what: what, timed: [sample]))
        let landed = live.waitFor(Timing.gitTimeout) { live.stagedFiles(repo).contains(first) } != nil
        log.add(PassRules.expect("L7b", landed, "git index has \(first) staged after the refresh: \(landed)"))
        live.shoot("L7a", into: log)
        try rollback(live, log)
        try findInFiles(live, log)
    }

    /// Hover the row, click its Stage button, time until the row is in Staged (or gone from Changes).
    static func stage(_ file: String, _ live: Live) throws -> TimedSample {
        let row = try live.row(file)
        let list = try live.listScope(showing: file)
        try live.input.move(to: live.centre(row.frame))
        live.pause(Timing.hoverHold)
        let snap = live.snapshot()
        guard let stage = snap.frame(UIFinders.element(
            snap.nodes,
            label: UILabels.stage,
            role: "AXButton",
            inside: row.frame
        )) else {
            throw Blocked(description: "the hovered row \(file) shows no \"\(UILabels.stage)\" button in AX")
        }
        try live.input.move(to: live.centre(stage))
        live.pause(Timing.sweepStep)
        return try live
            .timedClick(at: live.centre(stage)) { live.section(of: file, in: list) != UILabels.changesSection }
    }

    static func rollback(_ live: Live, _ log: SubLog) throws {
        let repo = FixturePlan.large
        let file = "item-1.txt"
        let lock = live.fixtures.path(repo).appendingPathComponent(".git/index.lock")
        try live.fixtures.write("", to: lock)
        defer {
            // try?: the lock may already be gone; the work folder is deleted after the run anyway.
            try? FileManager.default.removeItem(at: lock)
        }
        _ = try stage(file, live)
        let back = live.waitFor(Timing.gitTimeout) { live.section(of: file) == UILabels.changesSection } != nil
        let error = live.waitFor(Timing.gitTimeout) { live.showsText(UILabels.stageFailurePrefix) } != nil
        log.add(PassRules.expect(
            "L7c",
            back && error,
            "Stage with .git/index.lock present: row back in Changes=\(back), stage error shown=\(error)"
        ))
        live.shoot("L7c", into: log)
    }

    static func findInFiles(_ live: Live, _ log: SubLog) throws {
        try live.menu(UILabels.Menu.findInFiles)
        live.pause(Timing.settle)
        guard live.focus() == .textField else {
            throw Blocked(description: "Find in Files did not focus its query field (owner \(live.focus().rawValue))")
        }
        try live.type("ite")
        guard live.waitFor(Timing.gitTimeout, { !live.showsText(UILabels.searching) }) != nil else {
            throw Blocked(
                description: "Find in Files kept \"\(UILabels.searching)\" for \(Timing.gitTimeout) s; no quiet start"
            )
        }
        let sample = try live.timedAction {
            try live.type("m")
        } until: {
            live.showsText(UILabels.searching)
        }
        log.add(PassRules.latency(
            "L7d",
            what: "\"\(UILabels.searching)\" after a keystroke in Find in Files",
            timed: [sample]
        ))
        live.shoot("L7d", into: log)
        try live.key(.escape)
        live.pause(Timing.settle)
    }
}
