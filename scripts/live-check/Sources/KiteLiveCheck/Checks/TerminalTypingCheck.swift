import Foundation
import LiveCheckCore

/// H (Kite terminal): in-sync; "+" opens a new tab, which must show a Kite terminal text area. The terminal gets the
/// focus (AXFocused), then `cat > fixtures/typed-<id>.txt` is typed, and once the file exists (the shell ran it)
/// "git push" + Return is typed 10 times as fast as the gate allows, then ⌃D. Pass: the file holds exactly 10 lines
/// "git push".
/// The Vietnamese part is the catalog's manual part: OpenKey Telex is a global event tap, and key events posted to the
/// copy's PID bypass it, so no Telex composition can be produced, and the fast typing here is not Telex's fast typing
/// either.
/// The projects are closed afterwards.
struct TerminalTypingCheck: Check {
    let id: String

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TerminalDriver(context: context)
        return try await driver.session(cleanup: {}, { verdict in
            try await driver.open(FixtureContents.inSyncRepo)
            try await driver.newTab()
            let window = try driver.window()
            let hasKiteText = try await Waiter.until(timeout: Timing.terminalUIWait) {
                driver.workspace.terminal(in: window) != nil
            }
            verdict.require(
                hasKiteText,
                "the new tab is a Kite terminal",
                seen: hasKiteText ? "a Kite terminal text area" : "no Kite text area"
            )
            guard hasKiteText else { return }
            try await driver.workspace.focusTerminal()
            try await typeLines(driver, &verdict)
        })
    }

    private func typeLines(_ driver: TerminalDriver, _ verdict: inout TerminalVerdict) async throws {
        let gate = driver.context.gate
        let file = driver.context.fixture("typed-\(id).txt")
        // try?: the file is absent on a fresh fixture set; it must not exist before `cat` makes it.
        try? FileManager.default.removeItem(at: file)
        try await gate.type("cat > '\(file.path)'")
        try await gate.send(KeyStroke(.returnKey))
        let made = try await Waiter.until(timeout: Timing.typedFileWait) {
            FileManager.default.fileExists(atPath: file.path)
        }
        guard made else {
            verdict.require(
                false,
                "the terminal runs the typed `cat` (keyboard focus in the terminal)",
                seen: "\(file.lastPathComponent) never appeared"
            )
            return
        }
        for _ in 0 ..< Limits.gitPushRepeats {
            try await gate.type(TerminalLabels.gitPush)
            try await gate.send(KeyStroke(.returnKey))
        }
        try await gate.send(KeyStroke(.d, [.control]))
        var wrong: [String] = []
        _ = try await Waiter.until(timeout: Timing.typedFileWait) {
            let text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
            // try?: the file is still being written; an unreadable moment counts as "not yet".
            wrong = TerminalText.wrongLines(in: text, expected: TerminalLabels.gitPush, count: Limits.gitPushRepeats)
            return wrong.isEmpty
        }
        verdict.require(
            wrong.isEmpty,
            "\"git push\" typed fast \(Limits.gitPushRepeats)× arrives intact",
            seen: wrong.isEmpty ? "\(Limits.gitPushRepeats) exact lines" : wrong.joined(separator: " | ")
        )
    }
}
