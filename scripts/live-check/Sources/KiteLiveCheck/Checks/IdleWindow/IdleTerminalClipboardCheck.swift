import Foundation
import LiveCheckCore

/// IW.term (IDLEWIN, classic mode): copy and paste in p1's Kite terminal with real ⌘ keys (no background route). The
/// last command's output is selected (Select Output of Last Command, else Select All by its key) and copied by Copy's
/// key; `echo P-` typed, Paste's key and Return print P-IWCOPY-23: the copied text came back through the clipboard.
/// The harness never reads or writes the pasteboard.
struct IdleTerminalClipboardCheck: Check {
    let id = "IW.term"
    static let project = "p1"
    static let copyCommand = "echo IWCOPY-$((20+3))"
    static let copyOutput = "IWCOPY-23"
    static let pastePrefix = "echo P-"
    static let pasted = "P-IWCOPY-23"
    static let selectOutput = "Select Output of Last Command" // Terminal terminal.menu.selectLastOutput

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        try await runOnMain(context)
    }

    @MainActor
    private func runOnMain(_ context: CheckContext) async throws -> CheckOutcome {
        let workspace = V1Workspace(context: context)
        let kit = IdleWindowSupport(context: context)
        var verdict = EditorVerdict()
        do {
            try await workspace.openKiteProjects([Self.project])
            try await workspace.run(Self.copyCommand)
            _ = try await workspace.waitForText { $0.contains(Self.copyOutput) }
            try await kit.step("copy", &verdict) { try await copy(kit, workspace, &$0) }
            try await kit.step("paste", &verdict) { try await paste(kit, workspace, &$0) }
        } catch {
            await workspace.endSession(stopping: [])
            throw error
        }
        await workspace.endSession(stopping: [])
        return verdict.outcome
    }

    @MainActor
    private func copy(_ kit: IdleWindowSupport, _ workspace: V1Workspace, _ verdict: inout EditorVerdict) async throws {
        try await workspace.focusTerminal()
        if let item = kit.menuItem(title: Self.selectOutput), item.isEnabled == true,
           let stroke = EditorAX.keyStroke(of: item)
        {
            try await workspace.context.gate.sendReal(stroke, what: Self.selectOutput)
        } else if let item = kit.menuItem(title: Self.selectOutput), item.isEnabled == true {
            try workspace.context.gate.press(item)
        } else {
            verdict.note("\(Self.selectOutput) not available; Select All's key used")
            let stroke = kit.key(of: "Select All", fallback: KeyStroke(.a, [.command]))
            try await workspace.context.gate.sendReal(stroke, what: "Select All")
        }
        try await workspace.context.gate.sendReal(
            kit.key(of: "Copy", fallback: KeyStroke(.c, [.command])),
            what: "Copy"
        )
        try await Waiter.pause(.milliseconds(300))
        verdict.note("selected and copied (checked by the paste)")
    }

    @MainActor
    private func paste(
        _ kit: IdleWindowSupport,
        _ workspace: V1Workspace,
        _ verdict: inout EditorVerdict
    ) async throws {
        try await workspace.focusTerminal()
        try await workspace.context.gate.type(Self.pastePrefix)
        try await workspace.context.gate.sendReal(
            kit.key(of: "Paste", fallback: KeyStroke(.v, [.command])),
            what: "Paste"
        )
        try await Waiter.pause(.milliseconds(500))
        try await workspace.context.gate.send(KeyStroke(.returnKey))
        let ran = try await workspace.waitForText { $0.contains(Self.pastePrefix + Self.copyOutput) }
        verdict.expect(
            ran,
            "the terminal's copied output, pasted by Paste's key after \"\(Self.pastePrefix)\", runs (\(Self.pasted))"
        )
    }
}
