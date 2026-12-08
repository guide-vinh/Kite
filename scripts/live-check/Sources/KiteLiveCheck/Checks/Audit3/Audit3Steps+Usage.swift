import CoreGraphics
import Foundation
import LiveCheckCore

/// USAGE: the steps that drive and read the account usage in the menu bar.
///
///     clickstatus (real-pointer click on the copy's status item; classic only: the menu bar may draw the item in
///         another process's window, so its place comes from the copy's own AX item)
///     expect-status-label <text> | expect-no-status-label <text> (the item's VoiceOver label; waits a usage round)
///     expect-panel-open | expect-panel-closed | expect-panel-label <text> | expect-no-panel-label <text>
///     expect-status-width <least> <most> (points) | wait-term <text> (until a terminal shows it)
///     expect-panel-on-screen (classic: the main display)
///     shotscreen <label> (the whole screen, menu bar included; GitHub-hosted runner only)
extension Audit3Steps {
    func runUsage(_ verb: String, _ rest: String, verdict: inout EditorVerdict) async throws -> Bool {
        let menuBar = attention.menuBar
        switch verb {
        case "clickstatus":
            guard let item = menuBar.statusItem else { throw EditorCheckError.notFound("the copy's status item") }
            let frame = try frame(of: item, "the status item")
            try await gate.pointerClick(at: CGPoint(x: frame.midX, y: frame.midY), isStatusItem: true)
        case "expect-status-label", "expect-no-status-label":
            let wanted = verb == "expect-status-label"
            let matched = try await Waiter.until(timeout: Timing.usageWait) {
                (menuBar.statusLabel ?? "").contains(rest) == wanted
            }
            verdict.expect(
                matched,
                "the status item \(wanted ? "says" : "does not say") \"\(rest)\" (is: \(menuBar.statusLabel ?? "none"))"
            )
        case "expect-panel-open", "expect-panel-closed":
            let wanted = verb == "expect-panel-open"
            let matched = try await Waiter.until(timeout: Timing.menuBarPanelWait) { (menuBar.panel != nil) == wanted }
            verdict.expect(matched, "the menu bar panel \(wanted ? "shows" : "is gone")")
        case "expect-panel-label", "expect-no-panel-label":
            let wanted = verb == "expect-panel-label"
            let matched = try await Waiter.until(timeout: Timing.usageWait) { panelSays(rest) == wanted }
            verdict.expect(matched, "the panel \(wanted ? "says" : "does not say") \"\(rest)\"")
        case "expect-status-width":
            let limits = rest.split(separator: " ").compactMap { Double($0) }
            guard limits.count == 2, let item = menuBar.statusItem else {
                throw EditorCheckError.notFound("expect-status-width needs `<least> <most>` and a status item")
            }
            let width = try frame(of: item, "the status item").width
            verdict.expect(
                width >= limits[0] && width <= limits[1],
                "the status item is \(rest) pt wide (is: \(width))"
            )
        case "expect-panel-on-screen":
            guard let panel = menuBar.panel else { throw EditorCheckError.notFound("the menu bar panel") }
            let frame = try frame(of: panel, "the panel")
            let screen = CGDisplayBounds(CGMainDisplayID())
            verdict.expect(screen.contains(frame), "the panel \(frame) is inside the screen \(screen)")
        case "wait-term":
            let shown = try await Waiter.until(timeout: Timing.attentionStateWait) {
                terminalTexts().contains { $0.contains(rest) }
            }
            verdict.expect(shown, "a terminal shows \"\(rest)\"")
        case "shotscreen": try await shotScreen(rest)
        default: return try await runTree(verb, rest, verdict: &verdict)
        }
        return true
    }

    private func panelSays(_ text: String) -> Bool {
        guard let panel = attention.menuBar.panel else { return false }
        return EditorAX
            .first(under: panel) { ($0.label ?? "").contains(text) || ($0.valueText ?? "").contains(text) } != nil
    }

    /// Never on a person's Mac: the whole screen holds their windows.
    private func shotScreen(_ label: String) async throws {
        guard ProcessInfo.processInfo.environment["RUNNER_ENVIRONMENT"] == "github-hosted" else {
            context.log("shotscreen skipped, not a hosted runner: \(label)")
            return
        }
        let url = context.evidence.nextScreenshotURL(checkID: context.currentCheckID)
        _ = try await context.tools.shell.run(context.tools.tool("screencapture"), ["-x", url.path])
        context.log("screenshot \(url.lastPathComponent): \(label)")
    }
}
