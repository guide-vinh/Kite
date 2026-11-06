#if KITE_LOCAL_RECORDINGS
    import Foundation

    /// `make replay-claude` (brief T16 B4): every `scrubbed/*.termrec` is re-verified (an unscrubbed file is refused),
    /// replayed against SwiftTerm (`ClaudeReplayComparison`) and inventoried (`SequenceExtractionReport`). The full
    /// report goes to `reports/<name>.txt` (0600; it contains screen text, so it stays in the ignored folder); the
    /// console gets counts per category and the decision paragraph only. Differences never fail the run.
    enum LocalClaudeReplayPipeline {
        /// What one replayed file prints: counts and sequence kinds, no text.
        struct Summary: Equatable {
            var file: String
            var comparison: String
            var decisionParagraph: String

            var lines: [String] {
                let report = LocalClaudeFolder.reportsName + "/" + LocalClaudeReplayPipeline.reportName(for: file)
                return [
                    "LocalClaude replay: \(file): \(comparison)",
                    "LocalClaude replay: \(file): report in \(report)",
                    "LocalClaude replay: \(file): \(decisionParagraph)",
                ]
            }
        }

        static func run(folder: LocalClaudeFolder, secrets: [String]) throws -> [Summary] {
            let verifier = LiveRecordingScrubber(secrets: secrets)
            let files = try LocalClaudeFolder.recordings(in: folder.scrubbed, name: LocalClaudeFolder.scrubbedName)
            try LocalClaudeFiles.ensureFolder(folder.reports)
            return try files.map { file in
                let name = file.lastPathComponent
                let recording = try LocalClaudeScrubPipeline.decode(file)
                do {
                    try verifier.verify(recording)
                } catch let error as LiveScrubError {
                    throw LocalClaudeError.unscrubbedInput(file: name, error)
                }
                let comparison = ClaudeReplayComparison.run(recording)
                let extraction = SequenceExtractionReport(recording)
                let report = "Recording \(name)\n\n" + comparison.text + "\n" + extraction.text
                try LocalClaudeFiles.write(report, to: folder.reports.appending(path: reportName(for: name)))
                return Summary(
                    file: name, comparison: comparison.summary, decisionParagraph: extraction.decisionParagraph
                )
            }
        }

        /// `<name without .termrec>.txt`.
        static func reportName(for file: String) -> String {
            URL(filePath: file).deletingPathExtension().appendingPathExtension(LocalClaudeFolder.reportExtension)
                .lastPathComponent
        }
    }
#endif
