import Foundation
import LiveCheckCore

/// The evidence folder of one run: screenshots named per check (`<id>.png`, `<id>-2.png`…), results.md,
/// results.txt and the log.
@MainActor
final class EvidenceStore {
    let folder: URL
    private var screenshotCounts: [String: Int] = [:]

    init(folder: URL) throws {
        self.folder = folder
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    var logURL: URL {
        folder.appendingPathComponent(EvidenceNaming.log)
    }

    /// The next free screenshot path for a check.
    func nextScreenshotURL(checkID: String) -> URL {
        let index = (screenshotCounts[checkID] ?? 0) + 1
        screenshotCounts[checkID] = index
        return folder.appendingPathComponent(EvidenceNaming.screenshotName(checkID: checkID, index: index))
    }

    func writeResults(_ summary: RunSummary, header: [String], exitStatus: RunExitStatus) throws {
        let footer = summary.footer(exitStatus: exitStatus)
        let text = (header + summary.lines.map(\.text) + [footer]).joined(separator: "\n") + "\n"
        try Data(text.utf8).write(to: folder.appendingPathComponent(EvidenceNaming.resultsText))
        let shots = Dictionary(summary.lines.map { ($0.id, screenshotPaths(checkID: $0.id)) }) { first, _ in first }
        let markdown = ResultsMarkdown.render(summary, header: header, screenshots: shots, exitStatus: exitStatus)
        try Data(markdown.utf8).write(to: folder.appendingPathComponent(EvidenceNaming.resultsMarkdown))
    }

    /// The screenshots of a check that were written (a failed capture leaves its name unused).
    func screenshotPaths(checkID: String) -> [String] {
        let count = screenshotCounts[checkID] ?? 0
        guard count > 0 else { return [] }
        return (1 ... count).map { index in
            folder.appendingPathComponent(EvidenceNaming.screenshotName(checkID: checkID, index: index)).path
        }.filter { FileManager.default.fileExists(atPath: $0) }
    }
}
