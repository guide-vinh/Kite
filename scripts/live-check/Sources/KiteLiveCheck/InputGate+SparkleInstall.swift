import Foundation
import LiveCheckCore

/// AR.sparkle (SPARKLEINSTALL): Check for Updates… and Sparkle's window buttons through the copy's hook. Background mode
/// only; the copy's answer is returned (a button not shown yet is not an error: the check tries again).
extension InputGate {
    func checkForUpdatesThroughHook() async throws -> HookReply {
        guard mode == .background else {
            throw InputGateError.needsIdle("\(BackgroundInput.needsIdlePrefix): Check for Updates needs the hook")
        }
        let id = UUID().uuidString
        stealWatch?.noteStep("check for updates")
        let reply = try await hook.send(CopyHook.checkForUpdatesCommand(id: id, pid: pid), id: id)
        console.line("hook check for updates: \(reply.detail)")
        return reply
    }

    func pressWindowButtonThroughHook(_ title: String) async throws -> HookReply {
        guard mode == .background else {
            throw InputGateError.needsIdle("\(BackgroundInput.needsIdlePrefix): a window button needs the hook")
        }
        let id = UUID().uuidString
        stealWatch?.noteStep("window button \(title)")
        return try await hook.send(CopyHook.windowButtonCommand(title, id: id, pid: pid), id: id)
    }
}
