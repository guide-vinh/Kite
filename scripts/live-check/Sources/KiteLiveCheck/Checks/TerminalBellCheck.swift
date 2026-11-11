import Foundation
import LiveCheckCore

/// I: in-sync (Kite engine). `printf '\a'` in the selected tab: that pill gets no bell mark (a tab in view is only
/// flashed). Then `sleep 2; printf '\a'` in tab 1 and "+" at once: tab 2 is selected when the bell rings, so pill 1's
/// combined label gets "Bell rang"; pressing pill 1 (AXPress, its default action) selects it and the mark goes.
/// The flash is not observable by AX (its overlay is hidden from Accessibility and lasts a moment); "no sound" is the
/// catalog's manual part.
struct TerminalBellCheck: Check {
    let id = "I"

    static let bellCommand = "printf '\\a'"

    static func delayedBell(_ seconds: String) -> String {
        "sleep \(seconds); \(bellCommand)"
    }

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TerminalDriver(context: context)
        return try await driver.session { verdict in
            try await driver.openKite([FixtureContents.inSyncRepo])
            let window = try driver.window()
            try await driver.workspace.run(Self.bellCommand)
            try await Waiter.pause(Timing.settleAfterInput)
            _ = await context.screenshot()
            let selected = driver.pills(in: window).first
            verdict.require(
                selected.map { !TerminalText.pillHasBell(TerminalAX.ownTexts($0)) } == true,
                "a bell in the tab in view leaves no mark",
                seen: label(selected)
            )
            verdict.person("the soft flash: not observable by AX (the flash overlay is hidden from Accessibility)")
            try await driver.workspace.run(Self.delayedBell(Timing.terminalBellDelayArgument))
            try await driver.newTab()
            let marked = try await Waiter.until(timeout: Timing.terminalBellWait) {
                driver.pills(in: window).first.map { TerminalText.pillHasBell(TerminalAX.ownTexts($0)) } == true
            }
            let first = driver.pills(in: window).first
            verdict.require(marked, "a bell in the tab not selected marks its pill", seen: label(first))
            guard let first else { return }
            try context.gate.press(first)
            let cleared = try await Waiter.until(timeout: Timing.terminalUIWait) {
                driver.pills(in: window).first.map { !TerminalText.pillHasBell(TerminalAX.ownTexts($0)) } == true
            }
            verdict.require(cleared, "selecting the tab removes the mark", seen: label(driver.pills(in: window).first))
        }
    }

    private func label(_ pill: AXElement?) -> String {
        pill.map { TerminalAX.ownTexts($0).compactMap(\.self).joined(separator: " / ") } ?? "no pill"
    }
}
