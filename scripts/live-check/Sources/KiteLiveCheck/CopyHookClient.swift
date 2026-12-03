import Foundation
import LiveCheckCore

/// LIVEFREE, `--mode background`: sends one command to the copy's Debug-only channel (`CopyHook`) as a local
/// distributed notification and waits for the copy's answer (`Timing.hookReplyWait`). Only `InputGate` uses it, after
/// its own checks (the copy's PID is in every command, and the app acts only on its own PID). The answer is observed
/// on the main run loop, which the CLI's async main runs while it awaits.
@MainActor
final class CopyHookClient {
    private let bundleID: String
    private var replies: [String: HookReply] = [:]
    private var observer: (any NSObjectProtocol)?

    init(bundleID: String) {
        self.bundleID = bundleID
    }

    /// Sends `userInfo` (made by `CopyHook`, its id under `CopyHook.Field.id`) and returns the copy's answer; throws
    /// `InputGateError.hookNoReply` when none comes in time (the copy is not a Debug build with the hook, or it hangs).
    func send(_ userInfo: [String: Any], id: String) async throws -> HookReply {
        startObserving()
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name(CopyHook.commandName(bundleID: bundleID)), object: nil, userInfo: userInfo,
            deliverImmediately: true
        )
        _ = try await Waiter.until(timeout: Timing.hookReplyWait) { replies[id] != nil }
        guard let reply = replies.removeValue(forKey: id) else {
            throw InputGateError.hookNoReply(Timing.hookReplyWait)
        }
        return reply
    }

    private func startObserving() {
        guard observer == nil else { return }
        observer = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name(CopyHook.replyName(bundleID: bundleID)), object: nil, queue: .main
        ) { [weak self] notification in
            let info = notification.userInfo
            guard let id = info?[CopyHook.Field.id] as? String, let reply = CopyHook.reply(info, id: id) else {
                return
            }
            MainActor.assumeIsolated {
                self?.replies[id] = reply
            }
        }
    }
}
