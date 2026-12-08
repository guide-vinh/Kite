import AppKit
import Foundation
import LiveCheckCore

/// ATTENTION (PLAN-021 track 3) A5 / A6: the coordinator hub the dashboard's Jump to Session and Send to Coordinator…
/// need, set up as HUB.dash sets it (`HubDashSetup`: the fixture hub and its projects alder, birch, cedar, the copy's
/// coordinator folder, a relaunch on the hub with its coordinator tab restored, the claude stub first on PATH there
/// with its echo on, so the pointer Kite types shows and a Return would show too).
///
///     hubsetup | hubcleanup | openfixture <path under the fixtures folder, e.g. hub-dash/alder>
///     expect-handoffs <count> (files in the hub's handoffs folder)
///     quitrelaunch (classic only: a normal quit, its Terminate question answered, then a launch: the windows and
///         tabs restore as after a user's ⌘Q; `relaunch` force-quits when a question holds the quit, which restores
///         no window)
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
        case "quitrelaunch": try await quitAndRelaunch()
        case "expect-handoffs":
            let folder = setup.hub.appending(path: Self.handoffFolder, directoryHint: .isDirectory)
            // try?: no folder yet is no handoff file.
            let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            verdict.expect(names.count == Int(rest), "\(rest) handoff file(s) in the hub (is: \(names.sorted()))")
        case "tab-ring": try await tabRing(rest, verdict: &verdict)
        case "tab-rows": try await tabRows(Int(rest) ?? 0, verdict: &verdict)
        default: return try await runHubSession(verb, rest, verdict: &verdict)
        }
        return true
    }

    private func quitAndRelaunch() async throws {
        guard gate.mode != .background else {
            throw InputGateError.needsIdle("quitrelaunch: the quit question activates the copy; hosted (classic) only")
        }
        guard let app = NSRunningApplication(processIdentifier: context.pid),
              context.identity.isCopy(bundleID: app.bundleIdentifier)
        else { throw EditorCheckError.notFound("the copy's running app (pid \(context.pid))") }
        app.terminate()
        let driver = UpdateRelaunchDriver(context: context)
        guard try await driver.waitForQuit(timeout: Timing.updateRelaunchQuitWait) else {
            throw EditorCheckError.timedOut("the copy quitting after its Terminate question")
        }
        try await context.relaunch()
        try await Waiter.pause(Self.openGap)
        context.log("quit (question answered) and relaunched")
    }

    /// The hub's handoff folder (`HubHandoffFileName.folderName`).
    static let handoffFolder = "handoffs"

    /// The time an opened project takes to show its window and terminal.
    static let openGap: Duration = .seconds(3)
}
