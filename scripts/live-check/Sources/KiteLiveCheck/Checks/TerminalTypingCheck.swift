import ApplicationServices
import Foundation
import LiveCheckCore

/// G (SwiftTerm) and H (Kite terminal): in-sync; Settings > Terminal > "Kite terminal (beta)" switched off (G) or on
/// (H) by AXPress; "+" opens a new tab, whose engine is checked (H: a Kite terminal text area shows; G: none, the
/// SwiftTerm view has no AX text). The terminal gets the focus (H: AXFocused; G: a PID-posted click in the panel),
/// then `cat > fixtures/typed-<id>.txt` is typed, and once the file exists (the shell ran it) "git push" + Return is
/// typed 10 times as fast as the gate allows, then ⌃D. Pass: the file holds exactly 10 lines "git push".
/// The Vietnamese part needs a person: OpenKey Telex is a global event tap, and key events posted to the copy's PID
/// bypass it, so no Telex composition can be produced, and the fast typing here is not Telex's fast typing either.
/// The switch is put back as it was, the projects closed.
struct TerminalTypingCheck: Check {
    let id: String
    let usesKiteEngine: Bool

    static let telexPart = """
    Vietnamese with OpenKey Telex (tieesng → tiếng, Vieejt → Việt, nguwowif → người, dduwowngf → đường, eej then \
    Backspace → empty) and "git push" ×10 typed fast with Telex on (never "git puâh"): OpenKey is a global event \
    tap and events posted to the copy's PID bypass it, so only a person typing on the keyboard can check this
    """

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TerminalDriver(context: context)
        var initial: Bool?
        return try await driver.session(cleanup: {
            guard let initial else { return }
            await driver.logging("putting the engine switch back") { try await setEngine(initial, driver) }
        }, { verdict in
            try await driver.open(FixtureContents.inSyncRepo)
            initial = try await setEngine(usesKiteEngine, driver)
            verdict.note("engine switch \(initial == true ? "on" : "off") → \(usesKiteEngine ? "on" : "off")")
            try await driver.newTab()
            let window = try driver.window()
            let hasKiteText = try await Waiter.until(timeout: Timing.terminalUIWait) {
                driver.workspace.terminal(in: window) != nil
            }
            verdict.require(
                hasKiteText == usesKiteEngine,
                "the new tab uses the \(usesKiteEngine ? "Kite" : "SwiftTerm") engine",
                seen: hasKiteText ? "a Kite terminal text area" : "no Kite text area"
            )
            if usesKiteEngine {
                try await driver.workspace.focusTerminal()
            } else {
                try await driver.clickIntoTerminal(window)
            }
            try await typeLines(driver, &verdict)
            verdict.person(Self.telexPart)
        })
    }

    /// Switches "Kite terminal (beta)" to `on` in Settings > Terminal; returns its state before.
    @discardableResult
    private func setEngine(_ on: Bool, _ driver: TerminalDriver) async throws -> Bool {
        let window = try await driver.openSettings()
        let query = AXQuery(role: kAXCheckBoxRole, label: TerminalLabels.kiteEngineSwitch)
        _ = try await driver.showTab(TerminalLabels.terminalTab, in: window, ready: query)
        let before = driver.switchIsOn(TerminalLabels.kiteEngineSwitch, in: window) ?? false
        try await driver.setSwitch(TerminalLabels.kiteEngineSwitch, on: on, in: window)
        try await driver.closeSettings()
        return before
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
