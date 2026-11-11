import Foundation
import LiveCheckCore

/// D: in-sync (Kite engine); the AI Session command is set to `kite-no-such-tool`; ⇧⌘T opens a new tab. Pass: the
/// window shows a notice naming kite-no-such-tool and "was not found in your login shell"; the new tab's terminal
/// text does not contain the command (nothing typed) and its shell answers a marker command (a plain shell); the
/// notice's "Dismiss" (×, AXPress) removes it. Then the field is cleared back to empty (checked in the settings).
struct TerminalAIMissingCheck: Check {
    let id = "D"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TerminalDriver(context: context)
        let tool = TerminalLabels.missingTool
        return try await driver.session(cleanup: {
            await driver.logging("clearing the AI command") { try await driver.setAICommand("") }
        }, { verdict in
            try await driver.openKite([FixtureContents.inSyncRepo])
            try await verdict.note("command field set by \(driver.setAICommand(tool))")
            let count = try await driver.startAISession {
                try await context.gate.send(KeyStroke(.t, [.command, .shift]))
            }
            verdict.note("⇧⌘T: \(count) tabs")
            let window = try driver.window()
            let noticed = try await Waiter.until(timeout: Timing.aiLookupWait) {
                TerminalText.noticeNames(tool, in: TerminalAX.texts(under: window))
            }
            let notice = TerminalAX.texts(under: window).first { $0.contains(tool) } ?? "(none)"
            verdict.require(noticed, "a notice names \(tool) as not found", seen: notice)
            _ = await context.screenshot()
            let text = driver.workspace.terminalText
            verdict.require(
                !TerminalText.showsTyped(tool, in: text),
                "the new tab typed nothing",
                seen: text.contains(tool) ? "the command is in the terminal" : "no command in the terminal"
            )
            let answers = try await driver.workspace.shellAnswers(tag: "D-shell")
            verdict.require(answers, "the new tab is a plain shell", seen: answers ? "marker printed" : "no marker")
            try await dismiss(driver, window, &verdict)
            try await verdict.note("command field cleared to empty by \(driver.setAICommand(""))")
        })
    }

    private func dismiss(_ driver: TerminalDriver, _ window: AXElement, _ verdict: inout TerminalVerdict) async throws {
        guard let button = TerminalAX.button(TerminalLabels.dismiss, under: window) else {
            verdict.require(false, "the notice's Dismiss (×) button", seen: "not found")
            return
        }
        try driver.context.gate.press(button)
        let gone = try await Waiter.until(timeout: Timing.terminalUIWait) {
            !TerminalText.noticeNames(TerminalLabels.missingTool, in: TerminalAX.texts(under: window))
        }
        verdict.require(gone, "× dismisses the notice", seen: gone ? "notice gone" : "notice still shown")
    }
}
