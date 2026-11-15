import AppKit
import Foundation
import UX1CheckCore

/// L6 (UX1-12): coming back from another app, one click on a pill or a tree row selects it. The "other app" is this
/// tool itself (it activates its own process), so no third app is touched; the guard allows the tool's PID as
/// frontmost only inside this check, and still requires the copy's window under the point.
@MainActor
enum L6FirstClickCheck {
    static func run(_ live: Live, _ log: SubLog) throws {
        try L1SwitchCheck.showProject(FixturePlan.projectA, live)
        try live.menu(UILabels.Menu.filesToolWindow)
        live.pause(Timing.settle)
        try live.ensureTabs(2)
        let strip = try live.strip()
        let target = try live.nonSelectedPill(strip)
        guard let pill = strip.frame(target) else { throw Blocked(description: "pill frame unreadable") }
        let row = try live.row(FixturePlan.editorFile)
        let stripScope = try live.stripScope()
        let listScope = try live.listScope(showing: FixturePlan.editorFile)

        let pillSample = try awayAndBack(live) {
            try live.timedClick(at: live.centre(pill)) { live.selectedPill(in: stripScope) == target }
        }
        log.add(PassRules.latency("L6a", what: "first click on a pill after an app switch", timed: [pillSample]))
        try live.activateCopy()
        let rowSample = try awayAndBack(live) {
            try live
                .timedClick(at: live.centre(row.frame)) { live.isRowSelected(FixturePlan.editorFile, in: listScope) }
        }
        log.add(PassRules.latency("L6b", what: "first click on a tree row after an app switch", timed: [rowSample]))
        try live.activateCopy()
    }

    /// Makes the tool frontmost, runs `click` (allowed with the tool frontmost), restores the guard. Throws `Blocked`
    /// when the system refused to make the tool frontmost (the check is then not judged).
    static func awayAndBack(_ live: Live, _ click: () throws -> TimedSample) throws -> TimedSample {
        let own = ProcessInfo.processInfo.processIdentifier
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApplication.shared.activate()
        guard live
            .waitFor(Timing.resultTimeout, { NSWorkspace.shared.frontmostApplication?.processIdentifier == own }) != nil
        else {
            throw Blocked(description: "the system did not make the tool frontmost (cooperative activation), so no "
                + "\"other app\" state could be made")
        }
        live.input.frontGuard.extraFrontmostPID = own
        defer { live.input.frontGuard.extraFrontmostPID = nil }
        return try click()
    }
}
