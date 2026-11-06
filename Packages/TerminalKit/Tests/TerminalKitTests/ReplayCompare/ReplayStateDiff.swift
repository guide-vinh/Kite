import Foundation

/// The differences between two checkpoint states and between two reply streams (brief T16 B2). Pure functions; the
/// tests feed them hand-made states.
enum ReplayStateDiff {
    static func differences(
        ours: ReplayScreenState,
        swiftTerm: ReplayScreenState,
        checkpoint: Int
    ) -> [ReplayDifference] {
        var differences: [ReplayDifference] = []
        func add(_ category: ReplayDifference.Category, _ location: String, _ ours: String, _ theirs: String) {
            differences.append(ReplayDifference(
                category: category, checkpoint: checkpoint, location: location, ours: ours, swiftTerm: theirs
            ))
        }
        if ours.isAlternateScreen != swiftTerm.isAlternateScreen {
            add(.screen, "screen", screenName(ours), screenName(swiftTerm))
        }
        for row in 0 ..< max(ours.rows.count, swiftTerm.rows.count) {
            let left = ours.rows.indices.contains(row) ? ours.rows[row] : ""
            let right = swiftTerm.rows.indices.contains(row) ? swiftTerm.rows[row] : ""
            if left != right {
                add(.text, "row \(row)", left, right)
            }
        }
        for (row, column, left, right) in styleDifferences(ours.styles, swiftTerm.styles) {
            add(.attributes, "row \(row) column \(column)", left.description, right.description)
        }
        if (ours.cursorRow, ours.cursorColumn) != (swiftTerm.cursorRow, swiftTerm.cursorColumn) {
            add(.cursor, "position", position(ours), position(swiftTerm))
        }
        if ours.cursorVisible != swiftTerm.cursorVisible {
            add(.cursor, "visibility", visibility(ours), visibility(swiftTerm))
        }
        for mode in ReplayModes.compared {
            if let left = ours.modes[mode], let right = swiftTerm.modes[mode], left != right {
                add(.modes, "mode \(mode)", onOff(left), onOff(right))
            }
        }
        return differences
    }

    /// Replies cut into one reply each (`ReplyText.lines`) and aligned in order (`ReplyAlignment`): every reply
    /// without a partner on the other side is one difference, located by its 1-based number on its own side, with
    /// `(none)` for the other side. Ours come first, then SwiftTerm's.
    static func replyDifferences(ours: [UInt8], swiftTerm: [UInt8], checkpoint: Int) -> [ReplayDifference] {
        let left = ReplyText.lines(of: ours)
        let right = ReplyText.lines(of: swiftTerm)
        let unmatched = ReplyAlignment.unmatched(left, right)
        let ourOnly = unmatched.left.map { index in
            ReplayDifference(
                category: .replies, checkpoint: checkpoint, location: "our reply \(index + 1)",
                ours: replyText(left[index]), swiftTerm: replyText(nil)
            )
        }
        let theirOnly = unmatched.right.map { index in
            ReplayDifference(
                category: .replies, checkpoint: checkpoint, location: "SwiftTerm reply \(index + 1)",
                ours: replyText(nil), swiftTerm: replyText(right[index])
            )
        }
        return ourOnly + theirOnly
    }

    /// Cells present in both grids whose styles differ, row by row.
    private static func styleDifferences(
        _ ours: [[ReplayCellStyle]],
        _ swiftTerm: [[ReplayCellStyle]]
    ) -> [(Int, Int, ReplayCellStyle, ReplayCellStyle)] {
        var result: [(Int, Int, ReplayCellStyle, ReplayCellStyle)] = []
        for row in 0 ..< min(ours.count, swiftTerm.count) {
            for column in 0 ..< min(ours[row].count, swiftTerm[row].count)
                where ours[row][column] != swiftTerm[row][column]
            {
                result.append((row, column, ours[row][column], swiftTerm[row][column]))
            }
        }
        return result
    }

    private static func replyText(_ reply: [UInt8]?) -> String {
        reply.map { ReplyText.text(of: $0).trimmingCharacters(in: .newlines) } ?? "(none)"
    }

    private static func screenName(_ state: ReplayScreenState) -> String {
        state.isAlternateScreen ? "alternate" : "normal"
    }

    private static func position(_ state: ReplayScreenState) -> String {
        "row \(state.cursorRow) column \(state.cursorColumn)"
    }

    private static func visibility(_ state: ReplayScreenState) -> String {
        state.cursorVisible ? "visible" : "hidden"
    }

    private static func onOff(_ value: Bool) -> String {
        value ? "set" : "reset"
    }
}
