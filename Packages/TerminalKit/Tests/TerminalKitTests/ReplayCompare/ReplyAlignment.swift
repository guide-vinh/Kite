/// Aligns two reply lists in order (brief T16 B2) with a longest common subsequence, so one extra or missing reply
/// does not make every later reply look different. Returns the indices that have no partner on the other side.
/// Above `ReplayComparisonLimits.maxAlignedReplies` replies per side the lists are compared index by index instead
/// (the table would grow too large).
enum ReplyAlignment {
    static func unmatched(_ left: [[UInt8]], _ right: [[UInt8]]) -> (left: [Int], right: [Int]) {
        guard left.count <= ReplayComparisonLimits.maxAlignedReplies,
              right.count <= ReplayComparisonLimits.maxAlignedReplies
        else {
            return byIndex(left, right)
        }
        let table = lengths(left, right)
        var leftOnly: [Int] = []
        var rightOnly: [Int] = []
        var row = 0
        var column = 0
        while row < left.count, column < right.count {
            if left[row] == right[column] {
                row += 1
                column += 1
            } else if table[row + 1][column] >= table[row][column + 1] {
                leftOnly.append(row)
                row += 1
            } else {
                rightOnly.append(column)
                column += 1
            }
        }
        return (leftOnly + Array(row ..< left.count), rightOnly + Array(column ..< right.count))
    }

    /// `table[i][j]`: the LCS length of `left[i...]` and `right[j...]`.
    private static func lengths(_ left: [[UInt8]], _ right: [[UInt8]]) -> [[Int]] {
        var table = Array(repeating: Array(repeating: 0, count: right.count + 1), count: left.count + 1)
        for row in stride(from: left.count - 1, through: 0, by: -1) {
            for column in stride(from: right.count - 1, through: 0, by: -1) {
                table[row][column] = left[row] == right[column]
                    ? table[row + 1][column + 1] + 1
                    : max(table[row + 1][column], table[row][column + 1])
            }
        }
        return table
    }

    private static func byIndex(_ left: [[UInt8]], _ right: [[UInt8]]) -> (left: [Int], right: [Int]) {
        let differing = (0 ..< max(left.count, right.count)).filter { index in
            !left.indices.contains(index) || !right.indices.contains(index) || left[index] != right[index]
        }
        return (differing.filter(left.indices.contains), differing.filter(right.indices.contains))
    }
}
