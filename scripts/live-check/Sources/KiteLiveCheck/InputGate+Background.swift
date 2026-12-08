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

    /// AR.relaunch / UW.wait: the update relaunch as Sparkle runs it (the copy's `updateRelaunch` hook command); the
    /// copy's answer says whether it held the relaunch. Background mode, or classic mode on a GitHub-hosted runner
    /// (`CopyHookPolicy`: the copy has its hook there too).
    func sendUpdateRelaunch() async throws -> HookReply {
        guard CopyHookPolicy.usesHook(mode: mode, environment: ProcessInfo.processInfo.environment) else {
            throw InputGateError.needsIdle("\(BackgroundInput.needsIdlePrefix): the update relaunch needs the hook")
        }
        let id = UUID().uuidString
        stealWatch?.noteStep("update relaunch")
        let reply = try await hook.send(CopyHook.updateRelaunchCommand(id: id, pid: pid), id: id)
        console.line("hook update relaunch: \(reply.detail)")
        return reply
    }

    /// Clicks the copy's visible sheet button titled `title` (AXPress on it fails while the copy is inactive).
    func pressSheetButton(_ title: String) async throws {
        guard mode == .background else {
            throw InputGateError.needsIdle("\(BackgroundInput.needsIdlePrefix): the sheet button needs the hook")
        }
        let id = UUID().uuidString
        stealWatch?.noteStep("sheet button \(title)")
        try await requireDone(hook.send(CopyHook.sheetButtonCommand(title, id: id, pid: pid), id: id), what: title)
    }

    /// LF.chatsend (CHATIMAGE): pastes `png` into the copy's Chat composer through the copy's own private pasteboard
    /// (`pasteImage`); the person's pasteboard is never touched. Background mode only.
    func pasteImageThroughHook(_ png: Data) async throws {
        guard mode == .background else {
            throw InputGateError.needsIdle("\(BackgroundInput.needsIdlePrefix): the image paste needs the hook")
        }
        try checkFocus()
        let id = UUID().uuidString
        try checkBackground(.text, name: "image paste")
        try await requireDone(hook.send(CopyHook.pasteImageCommand(png: png, id: id, pid: pid), id: id), what: "image")
    }

    /// IMGLINK: a click at `point` (global, top-left origin) with `modifiers`, which the copy hands to the view under
    /// it (`CopyHook.clickCommand`): the person's pointer is not moved and the copy is not activated. Background mode
    /// only; in the other modes `click(at:modifiers:)` posts it.
    func clickThroughHook(at point: CGPoint, modifiers: KeyModifiers) async throws {
        guard mode == .background else {
            throw InputGateError.needsIdle("\(BackgroundInput.needsIdlePrefix): the view click needs the hook")
        }
        try checkFocus()
        let id = UUID().uuidString
        stealWatch?.noteStep("view click")
        let command = CopyHook.clickCommand(at: point, modifiers: modifiers, id: id, pid: pid)
        try await requireDone(hook.send(command, id: id), what: "click")
    }

    /// A command the copy did not do has no background route: with the copy active the real key would have been used.
    func requireDone(_ reply: HookReply, what: String) throws {
        console.line("hook \(what): \(reply.detail)")
        guard reply.isDone else {
            throw InputGateError.needsIdle("\(BackgroundInput.needsIdlePrefix): \(what): \(reply.detail)")
        }
    }
}
