import Foundation
import UX1CheckCore

/// Session S1's checks, in an order that keeps each one's starting state: L3 needs a project with no file opened
/// yet (B), L12 counts tabs before L4–L6 add them, L7/L10/L11 use their own fixtures last.
@MainActor
enum S1Checks {
    static func run(_ live: Live, _ runner: CheckRunner, shellsOK: Bool) {
        runner.run("L3", live: live) { try L3NoEditorFocusCheck.run(live, runner.log("L3")) }
        runner.run("L1", live: live) { try L1SwitchCheck.run(live, runner.log("L1")) }
        runner.run("L2", live: live) { try L2FocusSwitchCheck.run(live, runner.log("L2")) }
        runner.run("L12", live: live) { try L12ShownProjectCheck.run(live, runner.log("L12")) }
        runner.run("L4", live: live) { try L4CardClickCheck.run(live, runner.log("L4")) }
        runner.run("L5", live: live) { try L5MovingTargetsCheck.run(live, runner.log("L5")) }
        runner.run("L14", live: live) { try L14TooltipCheck.run(live, runner.log("L14")) }
        runner.run("L6", live: live) { try L6FirstClickCheck.run(live, runner.log("L6")) }
        runner.run("L16", live: live) { try L16PillRenameCheck.run(live, runner.log("L16")) }
        runner.run("L15", live: live) { try L15RowPaceCheck.run(live, runner.log("L15")) }
        runner.run("L9", live: live) { try L9InfoCardCheck.run(live, runner.log("L9")) }
        if shellsOK {
            runner.run("L8", live: live) { try L8AISessionCheck.run(live, runner.log("L8"), toolExists: true) }
        } else {
            runner.log("L8").add(.blocked("L8-S1", "fixture shells did not verify"))
        }
        runner.run("L7", live: live) { try L7StageLatencyCheck.run(live, runner.log("L7")) }
        runner.run("L10", live: live) { try L10HeldSwitchCheck.run(live, runner.log("L10")) }
        runner.run("L11", live: live) { try L11CommitFocusCheck.run(live, runner.log("L11")) }
    }
}
