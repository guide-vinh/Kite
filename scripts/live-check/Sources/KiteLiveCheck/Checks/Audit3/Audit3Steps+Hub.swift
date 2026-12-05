import Foundation
import LiveCheckCore

/// ATTENTION (PLAN-021 track 3) A5 / A6: the coordinator hub the dashboard's Jump to Session and Send to Coordinator…
/// need, set up as HUB.dash sets it (`HubDashSetup`: the fixture hub and its projects alder, birch, cedar, the copy's
/// coordinator folder, a relaunch on the hub with its coordinator tab restored, the claude stub first on PATH there
/// with its echo on, so the pointer Kite types shows and a Return would show too).
///
///     hubsetup | hubcleanup | openfixture <path under the fixtures folder, e.g. hub-dash/alder>
extension Audit3Steps {
    /// The verbs of this extension; `false` when `verb` is not one of them.
    func runHub(_ verb: String, _ rest: String, verdict: inout EditorVerdict) async throws -> Bool {
        let setup = HubDashSetup(context: context, workspace: V1Workspace(context: context))
        switch verb {
        case "hubsetup":
            try await setup.prepare()
            let armed = try await setup.armStub()
            verdict.expect(armed, "claude resolves to the stub in the hub's coordinator tab")
            guard armed else { throw InputGateError.runAborted("hubsetup: claude is not the stub in the hub tab") }
        case "hubcleanup": await setup.cleanUp()
        case "openfixture":
            let url = context.fixture(rest)
            guard context.paths.isInsideAgentFolder(url) else {
                throw HarnessError.safetyRefusal("openfixture: \(url.path) is outside the agent folder")
            }
            try await context.openWithCopy([url])
            try await Waiter.pause(Self.openGap)
            context.log("opened fixture \(rest)")
        default: return false
        }
        return true
    }

    /// The time an opened project takes to show its window and terminal.
    static let openGap: Duration = .seconds(3)
}
