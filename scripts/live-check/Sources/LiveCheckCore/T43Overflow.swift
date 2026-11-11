import CoreGraphics
import Foundation

/// The overflow buttons of 43.6, read from their Accessibility labels (`TerminalTabOverflowLabel`): which pills each
/// lists, on which side, and whether its menu lists them in strip order (left ones, a divider, right ones). Pure.
public enum T43Overflow {
    /// The counts a button's label names: (`leading`, `trailing`), or `nil` when it is not an overflow label.
    public static func counts(label: String) -> (leading: Int, trailing: Int)? {
        let halves = label.components(separatedBy: " and ")
        if halves.count == 2, let left = side(halves[0], suffix: " on the left"),
           let right = side(halves[1], suffix: " on the right")
        {
            return (left, right)
        }
        guard halves.count == 1 else { return nil }
        if let left = side(label, suffix: " on the left") {
            return (left, 0)
        }
        if let right = side(label, suffix: "") {
            return (0, right)
        }
        return nil
    }

    /// "<n> more tab(s)<suffix>" → n.
    private static func side(_ text: String, suffix: String) -> Int? {
        guard text.hasSuffix(suffix) else { return nil }
        let body = text.dropLast(suffix.count)
        let words = body.split(separator: " ")
        guard words.count == 3, words[1] == "more", words[2] == "tab" || words[2] == "tabs",
              let count = Int(words[0]), count > 0
        else { return nil }
        return count
    }

    /// The indices of the pills wholly left of the viewport and wholly right of it (in strip order).
    public static func hidden(_ pills: [CGRect], viewport: CGRect, tolerance: CGFloat) -> (left: [Int], right: [Int]) {
        let left = pills.indices.filter { pills[$0].maxX <= viewport.minX + tolerance }
        let right = pills.indices.filter { pills[$0].minX >= viewport.maxX - tolerance }
        return (left, right)
    }

    /// The menu items expected for the hidden pills' names: the left ones, a divider ("") when both sides list
    /// pills, the right ones.
    public static func expectedMenu(left: [String], right: [String]) -> [String] {
        left.isEmpty || right.isEmpty ? left + right : left + [""] + right
    }
}
