import Foundation

/// A foldable region of a document (`FoldRegionFinder`): its header line stays visible and `hidden` (UTF-16 offsets)
/// is what folding hides. `hidden` starts on the header line (at its line break, or right after its opening bracket)
/// and is never empty.
struct FoldRegion: Sendable, Hashable {
    /// The 0-based header line, where the gutter shows the region's marker.
    let line: Int
    /// The hidden UTF-16 range: from the end of the header line (or after the opening bracket) to the end of the
    /// region's last line (or before the closing bracket).
    let hidden: Range<Int>
}

extension FoldRegion {
    /// The region of `header` through `last` that hides from the end of the header line to the end of the last
    /// line; `nil` unless `last` is after `header`.
    static func spanning(header: Int, last: Int, in lineIndex: LineIndex) -> FoldRegion? {
        guard last > header else {
            return nil
        }
        let start = NSMaxRange(lineIndex.contentRange(ofLine: header))
        let end = NSMaxRange(lineIndex.contentRange(ofLine: last))
        return end > start ? FoldRegion(line: header, hidden: start ..< end) : nil
    }
}
