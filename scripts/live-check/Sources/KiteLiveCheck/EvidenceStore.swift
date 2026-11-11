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

    func writeResults(_ summary: RunSummary, header: [String]) throws {
        let text = (header + summary.lines.map(\.text) + [summary.footer]).joined(separator: "\n") + "\n"
        try Data(text.utf8).write(to: folder.appendingPathComponent(EvidenceNaming.resultsText))
        let markdown = (["# Live check results", ""] + header.map { "- \($0)" } + [""]
            + summary.lines.map(\.markdown) + ["", summary.footer]).joined(separator: "\n") + "\n"
        try Data(markdown.utf8).write(to: folder.appendingPathComponent(EvidenceNaming.resultsMarkdown))
    }
}
