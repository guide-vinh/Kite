import CoreGraphics
import Foundation
import UX1CheckCore

/// L5 (UX1-07, 08): targets stay put under a still pointer: "+" while titles change, the next tab's × after a close,
/// the next row's Stage after a stage. Plus the general hover rule on a pill.
@MainActor
enum L5MovingTargetsCheck {
    static func run(_ live: Live, _ log: SubLog) throws {
        try L1SwitchCheck.showProject(FixturePlan.projectA, live)
        try live.clickInto(FocusClassifier.terminalLabel)
        try live.type(FixturePlan.titleLoop)
        try live.key(.returnKey)
        live.pause(Timing.settle)
        try plusClicks(live, log)
        try closeClicks(live, log)
        try hoverRule(live, log)
        try stopLoop(live)
        try stageClicks(live, log)
    }

    static func plusClicks(_ live: Live, _ log: SubLog) throws {
        let strip = try live.strip()
        let point = live.centre(strip.newTab)
        let before = strip.count
        try live.input.move(to: point)
        live.pause(Timing.settle)
        for _ in 0 ..< Limits.plusClicks {
            try live.input.click(at: point)
            live.pause(Timing.repeatGap)
        }
        live.pause(Timing.settle)
        let opened = (live.pillCount() ?? before) - before
        log.add(PassRules.allHits(
            "L5a",
            what: "\"+\" clicks at one point while the title changes",
            expected: Limits.plusClicks,
            observed: opened
        ))
        live.shoot("L5a", into: log)
        try framesStayPut(live, log)
    }

    /// P4: the pointer rests in the strip while the loop keeps changing a title: no pill moves.
    static func framesStayPut(_ live: Live, _ log: SubLog) throws {
        let before = try live.strip()
        live.pause(Timing.hoverHold * 2)
        let after = try live.strip()
        let still = before.count == after.count && before.pills.indices.allSatisfy { index in
            guard let one = before.frame(index), let two = after.frame(index) else { return false }
            return abs(one.minX - two.minX) <= Limits.frameTolerance && abs(one.width - two.width) <= Limits
                .frameTolerance
        }
        log.add(PassRules.expect(
            "L5g",
            still,
            "pill frames over \(Timing.hoverHold * 2) s of title changes with the "
                + "pointer in the strip: unchanged=\(still)"
        ))
        log.add(.needs("L5h", CheckCatalog.editorCloseNeed))
    }

    static func closeClicks(_ live: Live, _ log: SubLog) throws {
        var strip = try live.strip()
        guard let first = strip.frame(0) else { throw Blocked(description: "first pill unreadable") }
        try live.click(first) // selected = the first pill; the closes go to its right
        live.pause(Timing.settle)
        strip = try live.strip()
        let middle = strip.count / 2
        guard strip.count >= Limits.repeatedClicks + 2, let pill = strip.frame(middle) else {
            throw Blocked(description: "need \(Limits.repeatedClicks + 2) pills, have \(strip.count)")
        }
        try live.input.move(to: live.centre(pill))
        live.pause(Timing.hoverHold)
        let hovered = try live.strip()
        guard let close = hovered.snapshot.frame(UIFinders.closeButton(hovered.snapshot.nodes, inside: pill)) else {
            throw Blocked(description: "the hovered pill shows no \"\(UILabels.closeTab)\" button in AX")
        }
        let point = live.centre(close)
        let before = hovered.count
        try live.input.move(to: point)
        live.pause(Timing.sweepStep)
        for _ in 0 ..< Limits.repeatedClicks {
            try live.input.click(at: point)
            live.pause(Timing.repeatGap)
        }
        let after = try live.strip()
        log.add(PassRules.allHits(
            "L5b",
            what: "closes by repeated clicks at one × point",
            expected: Limits.repeatedClicks,
            observed: before - after.count
        ))
        log.add(PassRules.expect(
            "L5c",
            after.selected == 0,
            "no repeated click selected a tab instead: selected pill \(after.selected.map(String.init) ?? "none") (want 0)"
        ))
        live.shoot("L5b", into: log)
    }

    /// General hover rule: hover 1 s then click; fast sweep across the pills then click.
    static func hoverRule(_ live: Live, _ log: SubLog) throws {
        for (id, sweep) in [("L5d", false), ("L5e", true)] {
            let strip = try live.strip()
            let target = try live.nonSelectedPill(strip)
            guard let frame = strip.frame(target) else { throw Blocked(description: "pill frame unreadable") }
            if sweep {
                for other in strip.pills.indices.compactMap({ strip.frame($0) }) {
                    try live.input.move(to: live.centre(other))
                    live.pause(Timing.sweepStep)
                }
            }
            try live.input.move(to: live.centre(frame))
            live.pause(sweep ? Timing.sweepStep : Timing.hoverHold)
            let scope = try live.stripScope()
            let sample = try live.timedClick(at: live.centre(frame)) { live.selectedPill(in: scope) == target }
            let what = sweep ? "fast sweep, then one click on a pill" : "hover 1 s, then one click on a pill"
            log.add(PassRules.latency(id, what: what, timed: [sample]))
        }
    }

    static func stopLoop(_ live: Live) throws {
        let strip = try live.strip()
        if let first = strip.frame(0) {
            try live.click(first)
        }
        live.pause(Timing.settle)
        try live.clickInto(FocusClassifier.terminalLabel)
        try live.interruptTerminal()
    }

    static func stageClicks(_ live: Live, _ log: SubLog) throws {
        try live.menu(UILabels.Menu.changesToolWindow)
        live.pause(Timing.settle)
        let staged = live.stagedFiles(FixturePlan.projectA)
        let first = try live.row(FixturePlan.changedFiles[0])
        try live.input.move(to: live.centre(first.frame))
        live.pause(Timing.hoverHold)
        let snap = live.snapshot()
        guard let stage = snap.frame(UIFinders.element(
            snap.nodes,
            label: UILabels.stage,
            role: "AXButton",
            inside: first.frame
        )) else {
            throw Blocked(description: "the hovered Changes row shows no \"\(UILabels.stage)\" button in AX")
        }
        let point = live.centre(stage)
        try live.input.move(to: point)
        live.pause(Timing.sweepStep)
        for _ in 0 ..< Limits.repeatedClicks {
            try live.input.click(at: point)
            live.pause(Timing.repeatGap)
        }
        live.pause(Timing.settle)
        let added = live.stagedFiles(FixturePlan.projectA).subtracting(staged).count
        log.add(PassRules.allHits(
            "L5f",
            what: "rows staged by repeated clicks at one Stage point (git index)",
            expected: Limits.repeatedClicks,
            observed: added
        ))
        live.shoot("L5f", into: log)
    }
}
