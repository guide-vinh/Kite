import Foundation

/// Check E's reading of the branch button's Accessibility label, which Kite builds from the same counts as the drawn
/// "↑1 ↓2" (`SidebarBranchLine`, `BranchAccessory.spokenCounts`): "Branch main", "Branch main, 1 ahead",
/// "Branch main, 2 behind", "Branch main, 1 ahead, 2 behind".
public enum EditorBranchLabel {
    /// `Workspace.xcstrings` `branchAccessory.accessibility.branch` ("Branch %@"): the spoken head on a branch.
    public static func spokenBranch(_ name: String) -> String {
        "Branch \(name)"
    }

    /// The label shows a zero count in either spelling ("↑0", "↓0", "0 ahead", "0 behind").
    public static func showsZeroCount(_ label: String) -> Bool {
        label.contains("↑0") || label.contains("↓0") || count(before: "ahead", in: label) == 0
            || count(before: "behind", in: label) == 0
    }

    public static func ahead(_ label: String) -> Int? {
        count(before: "ahead", in: label) ?? count(after: "↑", in: label)
    }

    public static func behind(_ label: String) -> Int? {
        count(before: "behind", in: label) ?? count(after: "↓", in: label)
    }

    /// The branch name: the label up to the first comma.
    public static func branch(_ label: String) -> String {
        String(label.split(separator: ",", maxSplits: 1).first ?? "").trimmingCharacters(in: .whitespaces)
    }

    /// The number right before ` word` ("1 ahead" → 1).
    private static func count(before word: String, in label: String) -> Int? {
        number(in: label, pattern: "(\\d+)\\s+" + word)
    }

    /// The number right after `mark` ("↑1" → 1).
    private static func count(after mark: String, in label: String) -> Int? {
        number(in: label, pattern: NSRegularExpression.escapedPattern(for: mark) + "(\\d+)")
    }

    private static func number(in label: String, pattern: String) -> Int? {
        guard let expression = try? NSRegularExpression(pattern: pattern), // try?: the patterns are fixed and valid.
              let match = expression.firstMatch(in: label, range: NSRange(label.startIndex..., in: label)),
              let range = Range(match.range(at: 1), in: label)
        else { return nil }
        return Int(label[range])
    }
}
