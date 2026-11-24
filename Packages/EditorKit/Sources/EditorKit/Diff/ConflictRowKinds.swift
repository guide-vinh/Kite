/// The look of each line inside a conflicted file's regions (pure, UX2-42): the marker lines, our side (`<<<<<<<` to
/// `|||||||` or `=======`), their side (`=======` to `>>>>>>>`). A diff3 base section (`|||||||` to `=======`) is
/// neither side and looks like context. Regions are found as `ConflictDiffBuilder` finds them: an opening marker with
/// no closing one runs to the end of the file.
enum ConflictRowKinds {
    static let openMarker = "<<<<<<<"
    static let baseMarker = "|||||||"
    static let splitMarker = "======="
    static let closeMarker = ">>>>>>>"

    private enum Place {
        case outside
        case ours
        case base
        case theirs
    }

    /// The kind of each line inside a region, by its 1-based line number.
    static func kinds(of lines: [String]) -> [Int: DiffRow.Kind] {
        var result: [Int: DiffRow.Kind] = [:]
        var place = Place.outside
        for (index, line) in lines.enumerated() {
            let (kind, next) = step(line: line, place: place)
            if let kind {
                result[index + 1] = kind
            }
            place = next
        }
        return result
    }

    /// The number of regions in `lines`, open ones included.
    static func regionCount(of lines: [String]) -> Int {
        var count = 0
        var isInside = false
        for line in lines {
            if !isInside, line.hasPrefix(openMarker) {
                count += 1
                isInside = true
            } else if isInside, line.hasPrefix(closeMarker) {
                isInside = false
            }
        }
        return count
    }

    private static func step(line: String, place: Place) -> (DiffRow.Kind?, Place) {
        switch place {
        case .outside:
            line.hasPrefix(openMarker) ? (.conflictMarker, .ours) : (nil, .outside)
        case _ where line.hasPrefix(closeMarker):
            (.conflictMarker, .outside) // Closes the region from any side, as `ConflictDiffBuilder` does.
        case .ours:
            if line.hasPrefix(baseMarker) {
                (.conflictMarker, .base)
            } else if line.hasPrefix(splitMarker) {
                (.conflictMarker, .theirs)
            } else {
                (.conflictOurs, .ours)
            }
        case .base:
            line.hasPrefix(splitMarker) ? (.conflictMarker, .theirs) : (.context, .base)
        case .theirs:
            (.conflictTheirs, .theirs)
        }
    }
}
