import EditorKit
import Foundation

/// Splits a Find in Files preview line into runs of one look (`FindPreviewSegment`): cut at every token and match
/// boundary (UTF-16 offsets, clamped to the line), tabs expanded to `tabWidth` spaces, so SwiftUI's `Text` shows the
/// code as the editor indents it. Pure.
enum FindPreviewStyling {
    static func segments(
        of text: String,
        tokens: [SyntaxToken],
        matches: [Range<Int>],
        tabWidth: Int
    ) -> [FindPreviewSegment] {
        let line = text as NSString
        let length = line.length
        var cuts: Set<Int> = [0, length]
        for range in tokens.map(\.range) + matches {
            cuts.insert(min(max(range.lowerBound, 0), length))
            cuts.insert(min(max(range.upperBound, 0), length))
        }
        let bounds = cuts.sorted()
        let tab = String(repeating: " ", count: max(tabWidth, 1))
        return zip(bounds, bounds.dropFirst()).compactMap { lower, upper in
            guard upper > lower else { return nil }
            let piece = line.substring(with: NSRange(location: lower, length: upper - lower))
            return FindPreviewSegment(
                text: piece.replacingOccurrences(of: "\t", with: tab),
                role: tokens.first { $0.range.lowerBound <= lower && upper <= $0.range.upperBound }?.role,
                isMatch: matches.contains { $0.lowerBound <= lower && upper <= $0.upperBound }
            )
        }
    }
}
