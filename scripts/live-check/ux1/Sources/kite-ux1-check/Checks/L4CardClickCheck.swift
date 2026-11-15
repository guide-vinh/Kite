import CoreGraphics
import Foundation
import UX1CheckCore

/// L4 (UX1-05, 06): a click outside the anchored cards closes them AND reaches the view under them; the centred cards
/// stay modal; a click right after Esc is not eaten; a click on a card while it appears keeps it open.
@MainActor
enum L4CardClickCheck {
    static func run(_ live: Live, _ log: SubLog) throws {
        try L1SwitchCheck.showProject(FixturePlan.projectA, live)
        try live.ensureTabs(2)
        try branchPopupToPill(live, log)
        try branchPopupToTerminal(live, log)
        try branchPopupToButton(live, log)
        try historyToEditor(live, log)
        try escapeThenTerminal(live, log)
        try quickOpenStaysModal(live, log)
        try clickDuringAppear(live, log)
    }

    static func openBranchPopup(_ live: Live) throws {
        try live.menu(UILabels.Menu.branches)
        guard live.waitFor(Timing.resultTimeout, { live.isShowing(UILabels.branchPopup) }) != nil else {
            throw Blocked(description: "the branch popup did not open")
        }
        live.pause(Timing.settle)
    }

    static func branchPopupToPill(_ live: Live, _ log: SubLog) throws {
        let strip = try live.strip()
        let target = try live.nonSelectedPill(strip)
        guard let frame = strip.frame(target) else { throw Blocked(description: "pill frame unreadable") }
        try openBranchPopup(live)
        live.shoot("L4a-open", into: log)
        try live.click(frame)
        live.pause(Timing.settle)
        let closed = !live.isShowing(UILabels.branchPopup)
        let selected = (try? live.strip())?.selected == target // try?: no strip reads as "not selected"
        log.add(PassRules.expect(
            "L4a",
            closed && selected,
            "branch popup → one click on a pill: popup closed=\(closed), pill selected=\(selected)"
        ))
    }

    static func branchPopupToTerminal(_ live: Live, _ log: SubLog) throws {
        try openBranchPopup(live)
        try live.clickInto(FocusClassifier.terminalLabel)
        live.pause(Timing.shortSettle)
        let closed = !live.isShowing(UILabels.branchPopup)
        log.add(PassRules.expect(
            "L4b",
            closed && live.focus() == .terminal,
            "branch popup → one click on the terminal: closed=\(closed), owner \(live.focus().rawValue)"
        ))
    }

    static func branchPopupToButton(_ live: Live, _ log: SubLog) throws {
        let snap = live.snapshot()
        guard let button = snap.nodes.indices.first(where: {
            snap.nodes[$0].role == "AXButton" && snap.nodes[$0].label.hasPrefix("main")
        }).flatMap(snap.frame) else { throw Blocked(description: "the sidebar branch button (main) not found") }
        try openBranchPopup(live)
        try live.click(button)
        live.pause(Timing.staysClosed)
        log.add(PassRules.expect(
            "L4c",
            !live.isShowing(UILabels.branchPopup),
            "branch popup → click the branch button: closed and still closed after \(Timing.staysClosed) s"
        ))
    }

    static func historyToEditor(_ live: Live, _ log: SubLog) throws {
        try live.openInEditor(FixturePlan.editorFile)
        try live.menu(UILabels.Menu.commandHistory)
        guard live.waitFor(Timing.resultTimeout, { live.isShowing(UILabels.commandHistory) }) != nil else {
            throw Blocked(description: "Command History did not open")
        }
        live.pause(Timing.settle)
        try live.clickInto(FocusClassifier.editorLabel)
        let closed = !live.isShowing(UILabels.commandHistory)
        log.add(PassRules.expect(
            "L4d",
            closed && live.focus() == .editor,
            "Command History → click the editor: closed=\(closed), owner \(live.focus().rawValue)"
        ))
    }

    static func escapeThenTerminal(_ live: Live, _ log: SubLog) throws {
        let terminal = try live.textArea(FocusClassifier.terminalLabel)
        guard let frame = terminal.node.frame else { throw Blocked(description: "terminal frame unreadable") }
        let point = CGPoint(x: frame.midX, y: frame.midY)
        try live.menu(UILabels.Menu.openQuickly)
        guard live.waitFor(Timing.resultTimeout, { live.isShowing(UILabels.quickOpen) }) != nil
        else { throw Blocked(description: "Quick Open did not open") }
        live.pause(Timing.settle)
        try live.input.move(to: point)
        try live.key(.escape)
        live.pause(Timing.clickAfterEsc)
        try live.input.click(at: point)
        live.pause(Timing.settle)
        log.add(PassRules.focus(
            "L4e",
            what: "Quick Open, Esc, click the terminal \(Int(Timing.clickAfterEsc * 1000)) ms later",
            observed: live.focus(),
            allowed: [.terminal]
        ))
    }

    static func quickOpenStaysModal(_ live: Live, _ log: SubLog) throws {
        let strip = try live.strip()
        let target = try live.nonSelectedPill(strip)
        guard let frame = strip.frame(target) else { throw Blocked(description: "pill frame unreadable") }
        try live.menu(UILabels.Menu.openQuickly)
        guard live.waitFor(Timing.resultTimeout, { live.isShowing(UILabels.quickOpen) }) != nil
        else { throw Blocked(description: "Quick Open did not open") }
        live.pause(Timing.settle)
        try live.click(frame)
        live.pause(Timing.settle)
        let closed = !live.isShowing(UILabels.quickOpen)
        let selected = (try? live.strip())?.selected == target // try?: no strip reads as "not selected"
        log.add(PassRules.expect(
            "L4f",
            closed && !selected,
            "Quick Open → click a pill: closed=\(closed), pill selected=\(selected) (want closed, not selected)"
        ))
    }

    static func clickDuringAppear(_ live: Live, _ log: SubLog) throws {
        let opened = Date()
        try live.menu(UILabels.Menu.branches)
        live.pause(Timing.clickDuringAppear)
        let snap = live.snapshot()
        guard let field = snap.frame(snap.nodes.indices.first {
            snap.nodes[$0].label == UILabels.branchPopup && snap.nodes[$0].role == "AXTextField"
        })
        else {
            throw Blocked(
                description: "the branch popup field was not in AX \(Int(Timing.clickDuringAppear * 1000)) ms after opening"
            )
        }
        let delay = Date().timeIntervalSince(opened) * 1000
        try live.input.click(at: CGPoint(x: field.midX, y: field.midY))
        live.pause(Timing.settle)
        let open = live.isShowing(UILabels.branchPopup)
        log.add(PassRules.expect("L4g", open, String(
            format: "click on the branch popup's field %.0f ms after opening (appear animation 160 ms): open=%@",
            delay, String(open)
        )))
        if open {
            try live.key(.escape)
        }
        live.pause(Timing.settle)
    }
}
