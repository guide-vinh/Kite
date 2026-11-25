import Foundation
import LiveCheckCore

/// L2.sec.prompt (FR-TERM-88): in a Kite-engine tab of in-sync (Settings → Shell → "Secure input at password prompts"
/// at its default, on), `read -s` waits for a password (`L2SecretPrompt`, ended by its own timeout if the Return never
/// arrives). While it waits: the selected pill's combined label carries "Secure input on" and the harness reads
/// Secure Event Input on, held by the copy's PID. After Return: the prompt ends ("return"), the lock is gone and
/// Secure Event Input is off. When another process already holds Secure Event Input before the prompt, the copy's part
/// cannot be told apart: NOT RUN with that reading. Nothing is typed into the prompt but Return.
struct L2SecureInputCheck: Check {
    let id = "L2.sec.prompt"
    /// `Terminal.xcstrings` `terminal.tab.secureInput` and `terminal.tab.secureInput.help`.
    static let lockLabel = "Secure input on"
    static let lockHelp = "Secure input: other apps can't read or change your typing"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let before = SecureInputReader.current()
        guard !before.isHeldByOther(than: context.pid) else {
            return .notRun("Secure Event Input was already on before the prompt (\(before.summary)): another process "
                + "holds it, so the copy's part cannot be told apart")
        }
        let t43 = T43Driver(context: context)
        var lines = ["before: \(before.summary)"]
        return try await t43.terminal.session(cleanup: {
            await t43.terminal.logging("ending the prompt") { try await t43.workspace.interrupt() }
            await t43.finishClean()
        }, { verdict in
            try await t43.terminal.openKite([FixtureContents.inSyncRepo])
            try await t43.workspace.run(L2SecretPrompt.command(timeoutSeconds: Timing.secretPromptTimeoutSeconds))
            try await atPrompt(t43, &verdict, &lines)
            try await t43.context.gate.send(KeyStroke(.returnKey))
            try await afterPrompt(t43, &verdict, &lines)
            verdict.note("readout \(L2Evidence(context: context).readout(lines))")
        })
    }

    @MainActor
    private func atPrompt(_ t43: T43Driver, _ verdict: inout TerminalVerdict, _ lines: inout [String]) async throws {
        let pid = t43.context.pid
        var reading = SecureInputReader.current()
        let on = try await Waiter.until(timeout: Timing.secureInputWait) {
            reading = SecureInputReader.current()
            return try reading.isHeld(by: pid) && hasLock(t43.pill(0))
        }
        let texts = try TerminalAX.ownTexts(t43.pill(0)).compactMap(\.self)
        try verdict.require(
            hasLock(t43.pill(0)),
            "at the prompt: the pill shows the lock (\"\(Self.lockLabel)\")",
            seen: texts.joined(separator: " | ")
        )
        verdict.require(
            reading.isHeld(by: pid),
            "at the prompt: Secure Event Input on, held by the copy (pid \(pid))",
            seen: reading.summary
        )
        let help = try AXSearch.all(AXQuery(), under: t43.pill(0)).compactMap(\.help).contains(Self.lockHelp)
        if help {
            verdict.note("the lock's tooltip \"\(Self.lockHelp)\" is in AX")
        } else {
            verdict.person("the lock's tooltip \"\(Self.lockHelp)\": not in AX under the pill's combined element")
        }
        let shot = await t43.context.screenshot()
        lines += ["at the prompt (\(on ? "both seen" : "not both seen")): \(reading.summary)", "pill: " + texts
            .joined(separator: " | "), "screenshot \(shot.url?.lastPathComponent ?? shot.note ?? "missing")"]
    }

    @MainActor
    private func afterPrompt(_ t43: T43Driver, _ verdict: inout TerminalVerdict, _ lines: inout [String]) async throws {
        var ending: String?
        _ = try await t43.workspace.waitForText(timeout: Timing.secretPromptEndWait) { text in
            ending = L2SecretPrompt.ending(in: text)
            return ending != nil
        }
        if ending == L2SecretPrompt.timeoutWord {
            verdict.person("Return while Secure Event Input is on: the PID-posted Return did not reach the prompt "
                + "(it ended by its own timeout), so the off-switch was checked after the timeout")
        } else {
            verdict.require(ending == L2SecretPrompt.returnWord, "Return ends the prompt", seen: ending ?? "no marker")
        }
        let pid = t43.context.pid
        var reading = SecureInputReader.current()
        let off = try await Waiter.until(timeout: Timing.secureInputWait) {
            reading = SecureInputReader.current()
            return try !reading.isHeld(by: pid) && !hasLock(t43.pill(0))
        }
        try verdict.require(
            off,
            "after the prompt: the lock is gone and the copy no longer holds Secure Event Input",
            seen: reading.summary + "; pill: "
                + (TerminalAX.ownTexts(t43.pill(0)).compactMap(\.self).joined(separator: " | "))
        )
        let shot = await t43.context.screenshot()
        lines += ["after (\(ending ?? "no marker")): \(reading.summary)",
                  "screenshot \(shot.url?.lastPathComponent ?? shot.note ?? "missing")"]
    }

    @MainActor
    private func hasLock(_ pill: AXElement) -> Bool {
        TerminalAX.ownTexts(pill).contains { $0?.contains(Self.lockLabel) == true }
    }
}
