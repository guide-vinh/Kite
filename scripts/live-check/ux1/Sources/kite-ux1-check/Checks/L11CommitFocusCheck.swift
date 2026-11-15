import Foundation
import UX1CheckCore

/// L11 (UX1-17): after a successful commit the keyboard goes back to its owner before the field (the terminal); a
/// commit refused by a hook keeps it in the field and shows the failure card.
@MainActor
enum L11CommitFocusCheck {
    static func run(_ live: Live, _ log: SubLog) throws {
        let repo = FixturePlan.committing
        try L1SwitchCheck.showProject(repo, live)
        try live.menu(UILabels.Menu.changesToolWindow)
        live.pause(Timing.settle)
        let commits = { live.gitLines(repo, ["rev-list", "--count", "HEAD"]).first ?? "" }

        let countBefore = commits()
        try live.clickInto(FocusClassifier.terminalLabel)
        try live.clickInto(FocusClassifier.commitLabel)
        try live.type("Add the ready file")
        try live.key(.commandReturn)
        let committed = live.waitFor(Timing.gitTimeout) { commits() != countBefore } != nil
        guard committed
        else { throw Blocked(description: "⌘↩ in the commit field made no commit in \(Timing.gitTimeout) s") }
        live.pause(Timing.settle)
        log.add(PassRules.focus(
            "L11a",
            what: "after a successful commit (owner before the field: terminal)",
            observed: live.focus(),
            allowed: [.terminal]
        ))
        live.shoot("L11a", into: log)

        try live.fixtures.write("held\n", to: live.fixtures.path(repo).appendingPathComponent("ready-two.txt"))
        try live.fixtures.git(live.fixtures.path(repo), ["add", "ready-two.txt"])
        try live.fixtures.hook(live.fixtures.path(repo), "commit-msg", FixturePlan.failingCommitMsgHook)
        live.pause(Timing.settle * 2) // FSEvents refresh of the staged file
        let countMiddle = commits()
        try live.clickInto(FocusClassifier.terminalLabel)
        try live.clickInto(FocusClassifier.commitLabel)
        try live.type("Rejected by the hook")
        try live.key(.commandReturn)
        let card = live.waitFor(Timing.gitTimeout) { live.showsText(UILabels.commitRejected) } != nil
        live.pause(Timing.settle)
        log.add(PassRules.expect(
            "L11b",
            card && commits() == countMiddle,
            "hook refusal: failure card shown=\(card), no commit made=\(commits() == countMiddle)"
        ))
        log.add(PassRules.focus("L11c", what: "after a hook refusal", observed: live.focus(), allowed: [.commitField]))
        live.shoot("L11b", into: log)
    }
}
