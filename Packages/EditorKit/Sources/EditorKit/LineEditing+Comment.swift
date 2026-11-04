import Foundation

/// Toggle Line Comment (pure): when every non-blank line the selection touches starts with the comment marker (after
/// its indentation), the marker and one space after it are removed; otherwise the marker and a space are inserted at
/// the smallest indentation of those lines (blank lines stay as they are). The selection keeps covering the same text.
extension LineEditing {
    static func toggleComment(in text: NSString, selection: NSRange, prefix: String) -> LineEdit? {
        let block = LineBlock(touching: selection, in: text)
        let nonBlank = block.lines.indices.filter { !isBlank(block.lines[$0]) }
        guard !prefix.isEmpty, !nonBlank.isEmpty else {
            return nil
        }
        let isCommented = nonBlank.allSatisfy { isCommented(block.lines[$0], prefix: prefix) }
        let splices = isCommented
            ? nonBlank.map { uncommentSplice(line: $0, text: block.lines[$0], prefix: prefix) }
            : commentSplices(lines: nonBlank, of: block, prefix: prefix)
        return apply(splices, to: block, selection: selection)
    }

    private static let space = " "
    private static let indentationUnits: Set<UInt16> = [CodeUnit.space, CodeUnit.tab]

    private static func isBlank(_ line: String) -> Bool {
        line.allSatisfy(\.isWhitespace)
    }

    /// The UTF-16 length of the line's leading spaces and tabs.
    private static func indentation(of line: String) -> Int {
        line.utf16.prefix { indentationUnits.contains($0) }.count
    }

    private static func isCommented(_ line: String, prefix: String) -> Bool {
        let units = Array(line.utf16)
        return units.dropFirst(indentation(of: line)).starts(with: prefix.utf16)
    }

    private static func uncommentSplice(line: Int, text: String, prefix: String) -> LineSplice {
        let column = indentation(of: text)
        let units = Array(text.utf16)
        let afterPrefix = column + prefix.utf16.count
        let hasSpace = afterPrefix < units.count && units[afterPrefix] == CodeUnit.space
        return LineSplice(
            line: line, column: column, removedLength: prefix.utf16.count + (hasSpace ? 1 : 0), inserted: ""
        )
    }

    private static func commentSplices(lines: [Int], of block: LineBlock, prefix: String) -> [LineSplice] {
        let column = lines.map { indentation(of: block.lines[$0]) }.min() ?? 0
        return lines.map { LineSplice(line: $0, column: column, removedLength: 0, inserted: prefix + space) }
    }

    /// Applies `splices` (ascending lines) to the block's lines as one replacement of the whole block, and maps the
    /// selection: its start stays before text inserted where it starts, its end (and a caret) moves past it.
    private static func apply(_ splices: [LineSplice], to block: LineBlock, selection: NSRange) -> LineEdit {
        var lines = block.lines
        for splice in splices {
            lines[splice.line] = (lines[splice.line] as NSString).replacingCharacters(
                in: NSRange(location: splice.column, length: splice.removedLength), with: splice.inserted
            )
        }
        var starts: [Int] = []
        var offset = block.range.location
        for line in block.lines {
            starts.append(offset)
            offset += line.utf16.count + block.lineBreakLength
        }
        let points = splices.map { (at: starts[$0.line] + $0.column, splice: $0) }
        func map(_ location: Int, staysBeforeInsertion: Bool) -> Int {
            var delta = 0
            for (at, splice) in points {
                if location < at || (location == at && staysBeforeInsertion) {
                    break
                }
                if location < at + splice.removedLength {
                    return at + delta
                }
                delta += splice.inserted.utf16.count - splice.removedLength
            }
            return location + delta
        }
        let start = map(selection.location, staysBeforeInsertion: selection.length > 0)
        let end = selection.length > 0 ? map(NSMaxRange(selection), staysBeforeInsertion: false) : start
        return LineEdit(
            range: block.range,
            replacement: block.joined(lines, trailingBreak: block.endsWithBreak),
            selection: NSRange(location: start, length: end - start)
        )
    }
}
