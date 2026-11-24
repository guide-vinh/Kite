import Foundation
import UX1CheckCore

/// L10 (UX1-18): keys pressed while a branch switch runs are queued, the last one wins; a refused switch keeps the
/// card and moves nothing.
@MainActor
enum L10HeldSwitchCheck {
    static func run(_ live: Live, _ log: SubLog) throws {
        let repo = FixturePlan.switching
        try L1SwitchCheck.showProject(repo, live)
        try live.menu(UILabels.Menu.filesToolWindow)
        live.pause(Timing.settle)
        let filesShown = { (try? live.row(FixturePlan.refusedFile)) != nil } // try?: unlisted = Files hidden
        let filesBefore = filesShown()
        let tabsBefore = try live.strip().count
        let start = Date()
        try switchBranch(to: FixturePlan.slowBranch, live)
        try live.menu(UILabels.Menu.filesToolWindow)
        try live.menu(UILabels.Menu.newTerminalTab)
        let tabsDuring = live.pillCount() ?? -1
        // git moves HEAD before post-checkout runs, so "ended" is Kite's own view: the branch button names the branch.
        let ended = live.waitFor(Timing.gitTimeout) { branchButtonShows(FixturePlan.slowBranch, live) } != nil
        let held = Date().timeIntervalSince(start)
        guard ended, held >= Double(Timing.heldSwitchSeconds) - 1 else {
            throw Blocked(description: String(
                format: "the hook did not hold the switch (ended=%@ after %.1f s)",
                String(ended),
                held
            ))
        }
        live.pause(Timing.settle * 2)
        let tabsAfter = live.pillCount() ?? -1
        log.add(PassRules.expect(
            "L10a",
            tabsDuring == tabsBefore,
            "while git ran: tabs \(tabsBefore) → \(tabsDuring) (want unchanged)"
        ))
        log.add(PassRules.expect(
            "L10b",
            tabsAfter == tabsBefore + 1,
            "after git ended: tabs \(tabsBefore) → \(tabsAfter) (want +1, ⌘T queued)"
        ))
        log.add(PassRules.expect(
            "L10c",
            filesShown() == filesBefore,
            "Files shown \(filesBefore) → \(filesShown()) (want unchanged: the Files key was not last)"
        ))
        live.shoot("L10a", into: log)
        try refused(live, log)
    }

    static func refused(_ live: Live, _ log: SubLog) throws {
        let repo = FixturePlan.switching
        try live.fixtures.write("dirty\n", to: live.fixtures.path(repo).appendingPathComponent(FixturePlan.refusedFile))
        live.pause(Timing.settle * 2) // FSEvents refresh
        let tabs = live.pillCount() ?? -1
        let headBefore = head(live)
        try switchBranch(to: FixturePlan.refusedBranch, live)
        live.pause(Double(Timing.heldSwitchSeconds)) // the refusal has no event to watch for, only time
        let cardStays = live.isShowing(UILabels.branchPopup)
        let same = head(live) == headBefore && (live.pillCount() ?? -1) == tabs
        log.add(PassRules.expect(
            "L10d",
            cardStays && same,
            "refused switch: card still shown=\(cardStays), HEAD and tabs unchanged=\(same)"
        ))
        live.shoot("L10d", into: log)
        if cardStays {
            try live.key(.escape)
        }
    }

    /// Branch popup, type the branch name, Return.
    static func switchBranch(to branch: String, _ live: Live) throws {
        try L4CardClickCheck.openBranchPopup(live)
        try live.type(branch)
        live.pause(Timing.settle)
        try live.key(.returnKey)
    }

    static func branchButtonShows(_ branch: String, _ live: Live) -> Bool {
        // The popup's own rows also start with branch names: only the sidebar button counts, with the popup gone.
        let nodes = live.snapshot().nodes
        return UIFinders.first(nodes, label: UILabels.branchPopup) == nil
            && nodes.contains { $0.role == "AXButton" && $0.label.hasPrefix(branch) }
    }

    static func head(_ live: Live) -> String {
        live.gitLines(FixturePlan.switching, ["rev-parse", "--abbrev-ref", "HEAD"]).first ?? ""
    }
}
