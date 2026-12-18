import AppKit
import ApplicationServices
import Foundation
import LiveCheckCore

/// I: in-sync (Kite engine). `printf '\a'` in the selected tab: that pill gets no mark (a tab in view is only
/// flashed); with the system's Reduce Motion on (the hosted runner's image) it gets "Bell rang" instead of the flash,
/// never "Needs you" (`AttentionMark.inViewBell`). Then `sleep 2; printf '\a'` in that tab and "+" at once: the new tab
/// is selected when the bell rings,
/// so the bell's tab needs the user and its pill's combined label gets "Needs you". The bell's tab is the pill that
/// was selected (`AXSelected`), not the first one: tabs of earlier checks can be restored (HARNESS2 run 1 had seven,
/// the bell's the sixth) (step 50 A3, `terminal.tab.needsYou`; before it was
/// "Bell rang"); pressing that pill (AXPress, its default action) selects it and every mark goes.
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
            try context.gate.requireActiveCopy("a bell's mark in the tab in view")
            try await driver.workspace.run(Self.bellCommand)
            try await Waiter.pause(Timing.settleAfterInput)
            _ = await context.screenshot()
            let pills = driver.pills(in: window)
            let index = pills.firstIndex(where: Self.isSelected) ?? 0
            let selected = pills.indices.contains(index) ? pills[index] : nil
            verdict.note("the bell's tab is pill \(index + 1) of \(pills.count)")
            // Reduce Motion is the session's setting, the same for the harness and the copy.
            let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            let expected = AttentionMark.inViewBell(reduceMotion: reduceMotion)
            verdict.require(
                selected.map { AttentionMark.pill(TerminalAX.ownTexts($0)) == expected } == true,
                reduceMotion
                    ? "with Reduce Motion on, a bell in the tab in view marks it \"\(TerminalLabels.pillBell)\" instead of a flash, not \"\(TerminalLabels.pillNeedsYou)\""
                    : "a bell in the tab in view leaves no mark",
                seen: label(selected)
            )
            try await driver.workspace.run(Self.delayedBell(Timing.terminalBellDelayArgument))
            try await driver.newTab()
            let bellPill = { () -> AXElement? in
                let all = driver.pills(in: window)
                return all.indices.contains(index) ? all[index] : nil
            }
            let marked = try await Waiter.until(timeout: Timing.terminalBellWait) {
                bellPill().map { TerminalText.pillNeedsYou(TerminalAX.ownTexts($0)) } == true
            }
            verdict.require(
                marked,
                "a bell in the tab not selected marks its pill \"\(TerminalLabels.pillNeedsYou)\"",
                seen: label(bellPill())
            )
            guard let marked = bellPill() else { return }
            try context.gate.press(marked)
            let cleared = try await Waiter.until(timeout: Timing.terminalUIWait) {
                bellPill().map { !TerminalText.pillHasMark(TerminalAX.ownTexts($0)) } == true
            }
            verdict.require(cleared, "selecting the tab removes the mark", seen: label(bellPill()))
        }
    }

    /// SwiftUI's selected trait reaches Accessibility as `AXSelected` (or value 1), as `T43Driver.isSelected` reads it.
    static func isSelected(_ pill: AXElement) -> Bool {
        pill.bool(kAXSelectedAttribute) == true || pill.valueText == "1"
    }

    private func label(_ pill: AXElement?) -> String {
        pill.map { TerminalAX.ownTexts($0).compactMap(\.self).joined(separator: " / ") } ?? "no pill"
    }
}
