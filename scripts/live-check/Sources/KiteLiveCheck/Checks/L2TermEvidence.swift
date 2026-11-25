import Foundation
import LiveCheckCore

/// The evidence of one L2 check at a decisive moment: a screenshot of the copy's window (`screencapture -l`, never the
/// whole screen) and an AX / state readout text file next to it (`EvidenceNaming.readoutName`: `<id>-ax.txt`,
/// `<id>-ax-2.txt`…). One instance per check run, so the readout numbers count from 1 per check. The readout holds
/// only what the check read from the copy (AX values of fixture text, labels, frames, settings it wrote).
@MainActor
final class L2TermEvidence {
    private let context: CheckContext
    private var readouts = 0

    init(context: CheckContext) {
        self.context = context
    }

    /// Takes the screenshot, writes `moment` and `lines` as the next readout, and returns a note naming both files
    /// (for the verdict, so results.md points at them).
    func record(_ moment: String, _ lines: [String], windowTitle: String? = nil) async -> String {
        let shot = await context.screenshot(windowTitle: windowTitle)
        let shotText = shot.url.map(\.lastPathComponent) ?? "none"
        let note = shot.note.map { " (\($0))" } ?? ""
        let readout = write(moment, lines)
        return "evidence \(moment): screenshot \(shotText)\(note), readout \(readout)"
    }

    /// Writes the next readout file and returns its name ("unwritten: …" when the write fails; logged).
    private func write(_ moment: String, _ lines: [String]) -> String {
        readouts += 1
        let name = EvidenceNaming.readoutName(checkID: context.currentCheckID, index: readouts)
        let url = context.evidence.folder.appendingPathComponent(name)
        let text = (["# \(context.currentCheckID): \(moment)"] + lines).joined(separator: "\n") + "\n"
        do {
            try Data(text.utf8).write(to: url)
            return name
        } catch {
            context.log("readout \(name): \(error.localizedDescription)")
            return "unwritten: \(error.localizedDescription)"
        }
    }
}
