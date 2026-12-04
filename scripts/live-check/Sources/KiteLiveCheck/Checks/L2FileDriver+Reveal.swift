import ApplicationServices
import Foundation
import LiveCheckCore

/// Whether the file tree reveals a file opened from the system (`L2.sfo.reveal`, `L2.sfo.cold`): its folders are
/// expanded (their rows are listed), its row is selected and lies inside the front window (scrolled into view).
extension L2FileDriver {
    /// `nil` when `file` is revealed below `folders` (outermost first), else what was seen instead.
    func revealProblem(of file: String, below folders: [String]) -> String? {
        guard let window = terminal.workspace.frontWindow else { return "no project window" }
        let rows = AXSearch.all(AXQuery(role: kAXRowRole), under: window)
        let texts = rows.map { TerminalAX.texts(under: $0).joined(separator: " ") }
        let missing = folders.filter { folder in !texts.contains { $0.contains(folder) } }
        guard missing.isEmpty else { return "folder rows missing: \(missing.joined(separator: ", "))" }
        guard let row = rows.first(where: {
            $0.bool(kAXSelectedAttribute) == true && TerminalAX.texts(under: $0).contains { $0.contains(file) }
        }) else {
            return "selected rows: \(selectedTreeRows().joined(separator: " | "))"
        }
        guard let rowFrame = TerminalAX.frame(of: row), let windowFrame = TerminalAX.frame(of: window),
              windowFrame.contains(CGPoint(x: rowFrame.midX, y: rowFrame.midY))
        else {
            return "the selected row is outside the window"
        }
        return nil
    }

    /// The checks' requirement line for `revealProblem`.
    func requireRevealed(_ file: String, below folders: [String], in verdict: inout TerminalVerdict) {
        let problem = revealProblem(of: file, below: folders)
        verdict.require(
            problem == nil, "the tree reveals \(file): folders expanded, row selected and in view",
            seen: problem ?? "revealed"
        )
    }
}
