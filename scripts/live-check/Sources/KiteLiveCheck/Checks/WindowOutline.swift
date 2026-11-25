import Foundation
import LiveCheckCore

/// When a lookup in a project window fails (LC2 run 2: rail, branch line, Changes chip, tree rows), the window's
/// Accessibility outline goes into the check's readout file: roles, subroles, titles, labels, identifiers and actions,
/// never values (no terminal or file text). A hidden `explore` launch shows no project window, so this is how the
/// next live run shows what the copy exposes. Read-only.
@MainActor
struct WindowOutline {
    let context: CheckContext

    /// Writes the outline of `window` (or of every window of the copy when `nil`) and returns
    /// "outline <file>" for the failure message.
    func record(_ window: AXElement?, reason: String) -> String {
        let windows = window.map { [$0] } ?? context.app.windows
        var lines = ["# outline after: \(reason)"]
        for item in windows {
            let count = AXSearch.all(AXQuery(), under: item, maxDepth: EditorLimits.windowSearchDepth).count
            let budget = count >= Limits.axSearchMaxNodes ? " (search budget reached)" : ""
            lines.append("## window \"\(item.title ?? "")\" id=\(item.identifier ?? "-"): \(count) elements\(budget)")
            lines.append(AXTreeDump.dump(item, maxDepth: EditorLimits.windowSearchDepth, values: false))
        }
        return "outline " + L2Evidence(context: context).readout(lines)
    }
}
