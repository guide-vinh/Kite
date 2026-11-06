import Foundation

/// Converts a character range from an accessibility client (brief T18 fix round 1, SEC-12). Foundation's
/// `Range(NSRange)` returns `nil` only for `NSNotFound`: it adds `location + length` unchecked, which traps on
/// overflow, and makes an invalid range from a negative length. Any app with Accessibility permission can send
/// such a range.
enum TerminalAccessibilityRange {
    /// `range` as `location ..< location + length`, or `nil` for `NSNotFound`, a negative location or length, or an
    /// end past `Int.max`.
    static func range(_ range: NSRange) -> Range<Int>? {
        guard range.location != NSNotFound, range.location >= 0, range.length >= 0 else {
            return nil
        }
        let (end, overflow) = range.location.addingReportingOverflow(range.length)
        guard !overflow else {
            return nil
        }
        return range.location ..< end
    }
}
