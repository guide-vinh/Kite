import Foundation
import LiveCheckCore

/// Background mode (LIVEFREE): the steps' "needs idle" refusal and keys and typing through the copy's command channel.
extension InputGate {
    /// In background mode: refuses a step without a route (`.needsIdle`) and notes the step for `stealWatch`.
    func checkBackground(_ step: BackgroundInput.Step, name: String) throws {
        guard mode == .background else { return }
        if let reason = BackgroundInput.needsIdleReason(step) {
            console.line("input refused: \(reason)")
            throw InputGateError.needsIdle(reason)
        }
        stealWatch?.noteStep(name)
    }

    func sendThroughHook(_ stroke: KeyStroke) async throws {
        try checkFocus()
        let id = UUID().uuidString
        guard let command = CopyHook.keyCommand(stroke, id: id, pid: pid) else {
            throw InputGateError.needsIdle("\(BackgroundInput.needsIdlePrefix): no characters known for \(stroke)")
        }
        try checkBackground(.key, name: "key \(stroke)")
        try await requireDone(hook.send(command, id: id), what: "\(stroke)")
    }

    func typeThroughHook(_ text: String) async throws {
        try checkFocus()
        let id = UUID().uuidString
        try checkBackground(.text, name: "typing")
        try await requireDone(hook.send(CopyHook.textCommand(text, id: id, pid: pid), id: id), what: "typing")
    }

    /// A command the copy did not do has no background route: with the copy active the real key would have been used.
    func requireDone(_ reply: HookReply, what: String) throws {
        console.line("hook \(what): \(reply.detail)")
        guard reply.isDone else {
            throw InputGateError.needsIdle("\(BackgroundInput.needsIdlePrefix): \(what): \(reply.detail)")
        }
    }
}
