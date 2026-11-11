import ApplicationServices
import Foundation
import LiveCheckCore

/// Settings > General > AI Session and starting an AI session (C, D).
extension TerminalDriver {
    /// Sets the AI Session command field (Settings > General) to `command` ("" = back to the default) and closes
    /// Settings. Returns how the text went in.
    @discardableResult
    func setAICommand(_ command: String) async throws -> String {
        let window = try await openSettings()
        let query = AXQuery(role: kAXTextFieldRole, label: TerminalLabels.aiSessionField)
        let field = try await showTab(TerminalLabels.generalTab, in: window, ready: query)
        let route = try await enter(command, into: field, settingKey: TerminalLabels.aiSessionKey)
        try await closeSettings()
        return route
    }

    /// Starts an AI session by `start` (⇧⌘T or the sparkle) and waits for the new pill. Returns the pill count.
    func startAISession(_ start: () async throws -> Void) async throws -> Int {
        let window = try window()
        let before = pills(in: window).count
        try await start()
        guard try await Waiter.until(timeout: Timing.terminalUIWait, { pills(in: window).count > before }) else {
            throw V1CheckError.timedOut("a new terminal tab for the AI session")
        }
        return pills(in: window).count
    }

    /// The header's sparkle button (New AI Session).
    func sparkle() throws -> AXElement {
        guard let button = try TerminalAX.button(TerminalLabels.newAISessionButton, under: window()) else {
            throw V1CheckError.notFound("the terminal header's \"\(TerminalLabels.newAISessionButton)\" button")
        }
        return button
    }

    /// The stand-in ran in the new tab: its output shows, and after its sleep the shell answers a marker command.
    func standInRan(tag: String, _ verdict: inout TerminalVerdict) async throws {
        let printed = try await workspace.waitForText(timeout: Timing.standInRunWait) {
            $0.contains(TerminalLabels.standInOutput)
        }
        verdict.require(
            printed,
            "the new tab prints \"\(TerminalLabels.standInOutput)\" (\(tag))",
            seen: printed ? "shown" : "not in the terminal text"
        )
        guard printed else { return }
        let answers = try await workspace.shellAnswers(tag: tag)
        verdict.require(
            answers,
            "the shell prompt is back after the stand-in (\(tag))",
            seen: answers ? "marker printed" : "no marker"
        )
    }
}
