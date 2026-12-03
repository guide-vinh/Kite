import CoreGraphics
import Foundation
import LiveCheckCore

/// DT.move (DRAGTABS): in-sync, one tab; the shell prints its PID. The real pointer drags the pill onto the editor
/// strip (it becomes an editor terminal tab), then that tab onto the panel's header (a pill again). The shell prints
/// the same PID, still a descendant of the copy. Runs only while `PointerDragPolicy` allows a real-pointer drag (the
/// Mac idle 20 s, the copy's windows under both ends); otherwise NOT RUN with the reason.
struct DragTabMoveCheck: Check {
    let id = "DT.move"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TermTabDriver(context: context)
        var refused: String?
        let outcome = try await driver.terminal.session(cleanup: {
            await driver.l2.t43.finishClean()
        }, { verdict in
            try await driver.terminal.openKite([FixtureContents.inSyncRepo])
            let before = try await driver.shellPID()
            verdict.require(before != nil, "the shell prints its PID", seen: before.map(String.init) ?? "none")
            guard let before else { return }
            refused = try await dragUp(driver, &verdict)
            guard refused == nil, !verdict.hasFailed else { return }
            refused = try await dragDown(driver, &verdict)
            guard refused == nil, !verdict.hasFailed else { return }
            let after = try await driver.shellPID()
            verdict.require(
                after == before, "the shell's PID is unchanged",
                seen: "before \(before), after \(after.map(String.init) ?? "none")"
            )
            let alive = try await driver.descendsFromCopy(before)
            verdict.require(alive, "the shell still descends from the copy", seen: alive ? "yes" : "not in its tree")
            await driver.terminal.captureProjectWindow()
        })
        return refused.map { .notRun("pointer drag not allowed: \($0)") } ?? outcome
    }

    /// The pill onto the editor strip, near its leading edge. Returns the refusal, if any.
    @MainActor
    private func dragUp(_ driver: TermTabDriver, _ verdict: inout TerminalVerdict) async throws -> String? {
        guard let pill = driver.panelPills().first.flatMap(TerminalAX.frame(of:)),
              let window = driver.workspace.frontWindow,
              let strip = AXSearch.first(AXQuery(label: V1Labels.editorTabs), under: window)
                  .flatMap(TerminalAX.frame(of:))
        else {
            verdict.require(false, "the pill and the editor strip are on screen", seen: driver.placement())
            return nil
        }
        let end = CGPoint(x: strip.minX + Limits.dragTabsEditorDropInset, y: strip.midY)
        if let refusal = try await drag(driver, from: CGPoint(x: pill.midX, y: pill.midY), to: end) {
            return refusal
        }
        let up = try await driver.waitForPlacement(top: 1, panel: 0)
        verdict.require(up, "the dragged pill is a terminal tab in the editor strip", seen: driver.placement())
        _ = await driver.context.screenshot()
        return nil
    }

    /// The editor terminal tab onto the panel header's "+" (the header is the panel strip's drop zone).
    @MainActor
    private func dragDown(_ driver: TermTabDriver, _ verdict: inout TerminalVerdict) async throws -> String? {
        guard let chip = driver.editorTerminalTabs().first.flatMap(TerminalAX.frame(of:)),
              let window = driver.workspace.frontWindow,
              let plus = AXSearch.first(AXQuery(label: TerminalLabels.newTabButton), under: window)
                  .flatMap(TerminalAX.frame(of:))
        else {
            verdict.require(
                false, "the editor terminal tab and the panel header are on screen", seen: driver.placement()
            )
            return nil
        }
        let start = CGPoint(x: chip.midX, y: chip.midY)
        if let refusal = try await drag(driver, from: start, to: CGPoint(x: plus.midX, y: plus.midY)) {
            return refusal
        }
        let back = try await driver.waitForPlacement(top: 0, panel: 1)
        verdict.require(back, "dragged back, it is a pill in the panel again", seen: driver.placement())
        return nil
    }

    /// One real-pointer drag, or the reason it may not run.
    @MainActor
    private func drag(_ driver: TermTabDriver, from start: CGPoint, to end: CGPoint) async throws -> String? {
        let gate = driver.context.gate
        if let refusal = gate.pointerDragRefusal(from: start, to: end) {
            return refusal
        }
        try await gate.pointerDrag(from: start, to: end, steps: Limits.pointerDragSteps)
        return nil
    }
}
