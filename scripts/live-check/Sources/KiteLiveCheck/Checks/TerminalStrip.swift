import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// The terminal tab strip of the front window for Q: its viewport (the horizontal scroll area holding the pills),
/// the pills' frames, the overflow button ("<N> more tabs", `TerminalTabOverflowMenu`) and "+".
@MainActor
struct TerminalStrip {
    let driver: TerminalDriver

    private var window: AXElement? {
        driver.workspace.frontWindow
    }

    /// The scroll area that holds the pills.
    func viewport() -> AXElement? {
        guard let window, let pill = driver.pills(in: window).first, let pillFrame = TerminalAX.frame(of: pill)
        else { return nil }
        return AXSearch.all(AXQuery(role: kAXScrollAreaRole), under: window).first { area in
            AXSearch.first(AXQuery(role: kAXButtonRole), under: area) != nil
                && TerminalAX.frame(of: area).map { $0.minY <= pillFrame.midY && $0.maxY >= pillFrame.midY } == true
        }
    }

    func pillFrames() -> [CGRect] {
        guard let window else { return [] }
        return driver.pills(in: window).compactMap(TerminalAX.frame(of:))
    }

    /// Indices of the pills shown whole in the viewport.
    func wholeIndices(_ viewport: CGRect) -> Set<Int> {
        let frames = pillFrames()
        return Set(frames.indices.filter { TerminalGeometry.isWhole(frames[$0], in: viewport) })
    }

    /// The overflow button for `hidden` pills, found by its label (any role: a SwiftUI menu button).
    func overflowButton(hidden: Int) -> AXElement? {
        guard let window else { return nil }
        return AXSearch.first(AXQuery(label: TerminalLabels.overflowLabel(hidden: hidden)), under: window)
    }

    /// The strip at rest: no cut pill; the overflow button names the hidden count and sits between the viewport
    /// and "+".
    func checkAtRest(_ moment: String, _ verdict: inout TerminalVerdict) {
        guard let area = viewport(), let frame = TerminalAX.frame(of: area) else {
            verdict.require(false, "\(moment): the strip's viewport (a scroll area with the pills)", seen: "none")
            return
        }
        let frames = pillFrames()
        let cut = TerminalGeometry.cutPills(frames, viewport: frame)
        let whole = TerminalGeometry.wholeCount(frames, viewport: frame)
        verdict.require(
            cut.isEmpty && whole > 0,
            "\(moment): only whole pills",
            seen: "\(whole) whole, cut \(cut), viewport \(TerminalGeometry.describe(frame))"
        )
        let hidden = frames.count - whole
        let overflow = overflowButton(hidden: hidden)
        let plus = window.flatMap { TerminalAX.button(TerminalLabels.newTabButton, under: $0) }
        let placed = overflow.flatMap(TerminalAX.frame(of:)).map { button in
            TerminalGeometry.isAfter(button, frame)
                && plus.flatMap(TerminalAX.frame(of:)).map { TerminalGeometry.isAfter($0, button) } == true
        }
        verdict.require(
            placed == true,
            "\(moment): \"\(TerminalLabels.overflowLabel(hidden: hidden))\" before \"+\"",
            seen: "overflow \(TerminalAX.describe(overflow)), + \(TerminalAX.describe(plus))"
        )
    }

    /// Opens the overflow menu and chooses its first item: a hidden pill must then be shown whole.
    func chooseHiddenTab(_ verdict: inout TerminalVerdict) async throws {
        guard let area = viewport(), let frame = TerminalAX.frame(of: area) else { return }
        let before = wholeIndices(frame)
        let hidden = pillFrames().count - before.count
        guard let button = overflowButton(hidden: hidden) else { return }
        try driver.context.gate.press(button)
        var item: AXElement?
        _ = try await Waiter.until(timeout: Timing.terminalUIWait) {
            item = AXSearch.first(AXQuery(role: kAXMenuItemRole), under: button)
            return item != nil
        }
        guard let item else {
            verdict.require(false, "the overflow menu lists the hidden tabs", seen: "no menu item")
            return
        }
        try driver.context.gate.press(item)
        try await Waiter.pause(Timing.stripSettle)
        let after = viewport().flatMap(TerminalAX.frame(of:)).map(wholeIndices) ?? []
        verdict.require(
            !after.subtracting(before).isEmpty,
            "choosing a tab in the menu scrolls it into view",
            seen: "whole pills \(before.sorted()) → \(after.sorted())"
        )
        checkAtRest("after the menu", &verdict)
    }

    /// One PID-posted wheel event over the strip; it must come to rest with whole pills.
    func scrollWheel(_ verdict: inout TerminalVerdict) async throws {
        guard let frame = viewport().flatMap(TerminalAX.frame(of:)) else { return }
        let before = wholeIndices(frame)
        try driver.context.gate.scroll(lines: Limits.stripScrollLines, at: CGPoint(x: frame.midX, y: frame.midY))
        try await Waiter.pause(Timing.stripSettle)
        let after = viewport().flatMap(TerminalAX.frame(of:)).map(wholeIndices) ?? []
        if after == before {
            verdict.person("the scroll wheel: a PID-posted wheel event did not move the strip; scroll it by hand")
            return
        }
        checkAtRest("after the scroll wheel", &verdict)
    }

    /// Closes pills (their "Close Tab" action, the last first) until one is left.
    func closeExtraTabs() async throws {
        while let window, driver.pills(in: window).count > 1, let last = driver.pills(in: window).last {
            let count = driver.pills(in: window).count
            guard let action = last.actionNames.first(where: { V1ActionName.matches($0, V1Labels.closeTabAction) })
            else { return }
            try driver.context.gate.perform(action, on: last)
            let closed = try await Waiter.until(timeout: Timing.terminalUIWait) {
                _ = try driver.workspace.answerTerminateIfAsked()
                return driver.pills(in: window).count < count
            }
            guard closed else { throw V1CheckError.timedOut("closing terminal tab \(count)") }
        }
    }
}
