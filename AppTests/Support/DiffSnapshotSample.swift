import CoreKit
import Foundation

/// G05's diff of `WordCounter.swift`, and the other states' results, for `GitDiffSnapshotTests`.
enum DiffSnapshotSample {
    private typealias Sample = DiffSample

    static let hunks: [GitDiffHunk] = [
        GitDiffHunk(oldStart: 12, oldCount: 7, newStart: 12, newCount: 9, heading: "func add(_ text: String)", lines: [
            Sample.line(.context, "    func add(_ text: String) {", old: 12, new: 12),
            Sample.line(
                .context,
                "        for word in text.split(whereSeparator: \\.isWhitespace) {",
                old: 13,
                new: 13
            ),
            Sample.line(.deletion, "            count += 1", old: 14, new: nil),
            Sample.line(.addition, "            count += word.count > 0 ? 1 : 0", old: nil, new: 14),
            Sample.line(.context, "            if word.count > longest.count {", old: 15, new: 15),
            Sample.line(.deletion, "                longest = String(word)", old: 16, new: nil),
            Sample.line(
                .addition, "                longest = String(word.trimmingCharacters(in: .punctuationCharacters))",
                old: nil, new: 16
            ),
            Sample.line(.addition, "                longestLength = longest.count", old: nil, new: 17),
            Sample.line(.context, "            }", old: 17, new: 18),
            Sample.line(.context, "        }", old: 18, new: 19),
            Sample.line(.context, "    }", old: 19, new: 20),
        ]),
        GitDiffHunk(oldStart: 27, oldCount: 2, newStart: 28, newCount: 5, heading: "enum Sample", lines: [
            Sample.line(.context, "    static let limit = 42", old: 27, new: 28),
            Sample.line(.addition, "    static let ratio = 0.75", old: nil, new: 29),
            Sample.line(.addition, "    /// The longest word, cached.", old: nil, new: 30),
            Sample.line(.addition, "    static var longestLength = 0", old: nil, new: 31),
            Sample.line(.context, "}", old: 28, new: 32),
        ]),
    ]

    static var longLine: [GitDiffHunk] {
        let long = String(repeating: "let value = compute(index, \"text\") + other; ", count: 12)
        return [GitDiffHunk(oldStart: 1, oldCount: 2, newStart: 1, newCount: 2, heading: "", lines: [
            Sample.line(.deletion, long + "old", old: 1, new: nil),
            Sample.line(.addition, long + "new", old: nil, new: 1),
            Sample.line(.context, "\tindented\twith\ttabs", old: 2, new: 2),
        ])]
    }

    /// Everything added or removed, from `hunks`' new or old text.
    static func whole(_ kind: GitDiffLineKind) -> [GitDiffHunk] {
        let texts = ["import Foundation", "", "struct Sample {", "    let name: String", "}"]
        let lines = texts.enumerated().map { index, text in
            Sample.line(
                kind, text, old: kind == .deletion ? index + 1 : nil, new: kind == .addition ? index + 1 : nil
            )
        }
        let isAdded = kind == .addition
        return [GitDiffHunk(
            oldStart: isAdded ? 0 : 1, oldCount: isAdded ? 0 : lines.count,
            newStart: isAdded ? 1 : 0, newCount: isAdded ? lines.count : 0, heading: "", lines: lines
        )]
    }

    static let conflict = """
    import Foundation

    struct Sample {
        let name: String
    <<<<<<< HEAD
        let count = 1
    =======
        let count = 2
    >>>>>>> feature/other
        let limit = 42
    }

    """

    /// Many hunks, to show a position part way down after ⌥↓.
    static var manyHunks: [GitDiffHunk] {
        Sample.hunks(lines: 600, perHunk: 40)
    }
}
