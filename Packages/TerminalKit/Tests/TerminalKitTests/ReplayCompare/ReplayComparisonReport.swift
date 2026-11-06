/// The result of one replay comparison (brief T16 B2): a value and a readable text, never an assertion. Spec Test
/// strategy B: SwiftTerm is not a source of expected values; each difference is judged against public xterm
/// behaviour later.
///
/// - `text` lists the differences per checkpoint and category, at most `ReplayComparisonLimits.listedPerCategory`
///   each, then `+N more`. It contains screen text: write it only to the ignored recordings folder.
/// - `summary` holds counts only and may go to the console.
struct ReplayComparisonReport: Equatable, Sendable {
    /// Checkpoints compared: one before each resize, one at the end.
    var checkpointCount = 0
    var differences: [ReplayDifference] = []
    /// TerminalCore gives the same snapshots and replies whether the output is fed as recorded or re-chunked.
    var isSelfConsistent = true

    var isEmpty: Bool {
        differences.isEmpty
    }

    func count(of category: ReplayDifference.Category) -> Int {
        differences.count(where: { $0.category == category })
    }

    /// One line, counts only: `checkpoints 3; screen 0, text 2, …; self-consistent yes`.
    var summary: String {
        let counts = ReplayDifference.Category.allCases.map { "\($0.rawValue) \(count(of: $0))" }
        return "checkpoints \(checkpointCount); " + counts.joined(separator: ", ")
            + "; self-consistent \(isSelfConsistent ? "yes" : "no")"
    }

    var text: String {
        var lines = [
            "Replay comparison: TerminalCore (ours) vs SwiftTerm, \(summary)",
            "Modes not comparable (SwiftTerm does not expose them): "
                + ReplayModes.notComparable.map(String.init).joined(separator: " "),
        ]
        for checkpoint in 0 ..< checkpointCount {
            let atCheckpoint = differences.filter { $0.checkpoint == checkpoint }
            let name = checkpoint == checkpointCount - 1 ? "end" : "before resize \(checkpoint + 1)"
            lines.append("Checkpoint \(checkpoint + 1) (\(name)): \(atCheckpoint.count) difference(s)")
            for category in ReplayDifference.Category.allCases {
                lines += Self.section(category, atCheckpoint.filter { $0.category == category })
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    private static func section(_ category: ReplayDifference.Category, _ differences: [ReplayDifference]) -> [String] {
        guard !differences.isEmpty else {
            return []
        }
        var lines = ["  \(category.rawValue) (\(differences.count))"]
        for difference in differences.prefix(ReplayComparisonLimits.listedPerCategory) {
            lines
                .append(
                    "    \(difference.location): ours \(quoted(difference.ours)) | SwiftTerm \(quoted(difference.swiftTerm))"
                )
        }
        let hidden = differences.count - ReplayComparisonLimits.listedPerCategory
        if hidden > 0 {
            lines.append("    +\(hidden) more")
        }
        return lines
    }

    private static func quoted(_ text: String) -> String {
        "\"" + text + "\""
    }
}
