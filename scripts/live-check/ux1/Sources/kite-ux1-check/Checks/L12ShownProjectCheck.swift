import Foundation
import UX1CheckCore

/// L12 (UX1-01 menus): with B shown, the menu keys act on B only; A, kept alive and hidden, is unchanged.
@MainActor
enum L12ShownProjectCheck {
    static func run(_ live: Live, _ log: SubLog) throws {
        try L1SwitchCheck.showProject(FixturePlan.projectA, live)
        let aTabs = try live.strip().count
        try L1SwitchCheck.showProject(FixturePlan.projectB, live)
        let bTabs = try live.strip().count

        try live.menu(UILabels.Menu.newTerminalTab)
        live.pause(Timing.settle)
        let bAfterNew = live.pillCount() ?? -1
        log.add(PassRules.expect(
            "L12a",
            bAfterNew == bTabs + 1,
            "New Terminal Tab with B shown: B's tabs \(bTabs) → \(bAfterNew)"
        ))

        try live.clickInto(FocusClassifier.terminalLabel)
        try live.closeFocusedTab(expecting: .terminal)
        let bAfterClose = live.pillCount() ?? -1
        log.add(PassRules.expect(
            "L12b",
            bAfterClose == bTabs,
            "Close Tab with B's terminal focused: B's tabs → \(bAfterClose)"
        ))

        try live.menu(UILabels.Menu.commit)
        live.pause(Timing.settle)
        log.add(PassRules.focus(
            "L12c",
            what: "Git > Commit… with B shown",
            observed: live.focus(),
            allowed: [.commitField]
        ))
        live.shoot("L12", into: log)
        try live.key(.escape)

        try L1SwitchCheck.showProject(FixturePlan.projectA, live)
        let aAfter = try live.strip().count
        log.add(PassRules.expect("L12d", aAfter == aTabs, "A's tabs after B's menu actions: \(aTabs) → \(aAfter)"))
        log.add(.needs("L12e", CheckCatalog.cursorNeed))
    }
}
