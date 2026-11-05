import Foundation

/// The line actions as pure text computations: each takes the text and the selection and returns the one replacement
/// to make (`LineEdit`), or `nil` when the action changes nothing (e.g. Move Line Up on the first line). All offsets
/// are UTF-16 units. Toggle Line Comment is in `LineEditing+Comment`.
enum LineEditing {
    /// Duplicate Line or Selection: a selection is inserted again right after itself and the copy is selected;
    /// without a selection the caret's line is inserted below it and the caret moves to the same place in the copy.
    static func duplicate(in text: NSString, selection: NSRange) -> LineEdit {
        if selection.length > 0 {
            let end = NSMaxRange(selection)
            return LineEdit(
                range: NSRange(location: end, length: 0),
                replacement: text.substring(with: selection),
                selection: NSRange(location: end, length: selection.length)
            )
        }
        let block = LineBlock(touching: selection, in: text)
        let line = text.substring(with: block.range)
        // The last line has no break of its own: the copy goes after a new one.
        let copy = block.endsWithBreak ? line : block.lineBreak + line
        return LineEdit(
            range: NSRange(location: NSMaxRange(block.range), length: 0),
            replacement: copy,
            selection: NSRange(location: selection.location + copy.utf16.count, length: 0)
        )
    }

    /// Delete Line: removes the lines the selection touches, with their line break (the last line takes the break
    /// before it). The caret goes to the start of the line that takes their place (the new last line at the end).
    /// `nil` for an empty text.
    static func deleteLines(in text: NSString, selection: NSRange) -> LineEdit? {
        let block = LineBlock(touching: selection, in: text)
        if block.endsWithBreak {
            return LineEdit(
                range: block.range,
                replacement: "",
                selection: NSRange(location: block.range.location, length: 0)
            )
        }
        guard block.range.location > 0 else {
            guard block.range.length > 0 else {
                return nil
            }
            return LineEdit(range: block.range, replacement: "", selection: NSRange(location: 0, length: 0))
        }
        var start = block.range.location - 1 // The `\n` before the last line, and a `\r` before it.
        if start > 0, text.character(at: start - 1) == CodeUnit.carriageReturn {
            start -= 1
        }
        let previous = LineBlock.wholeLines(touching: NSRange(location: start, length: 0), in: text)
        return LineEdit(
            range: NSRange(location: start, length: text.length - start),
            replacement: "",
            selection: NSRange(location: previous.location, length: 0)
        )
    }

    /// Move Line Up: the lines the selection touches swap with the line above; the selection moves with them. `nil`
    /// on the first line, and for the empty line after a final line break (it is the text's end, not a line to move).
    static func moveUp(in text: NSString, selection: NSRange) -> LineEdit? {
        let block = LineBlock(touching: selection, in: text)
        guard block.range.location > 0, block.range.length > 0 || block.range.location < text.length else {
            return nil
        }
        let previousRange = LineBlock.wholeLines(
            touching: NSRange(location: block.range.location - 1, length: 0),
            in: text
        )
        let previous = LineBlock(range: previousRange, in: text)
        let region = NSRange(location: previousRange.location, length: NSMaxRange(block.range) - previousRange.location)
        return LineEdit(
            range: region,
            replacement: block.joined(block.lines + previous.lines, trailingBreak: block.endsWithBreak),
            selection: NSRange(
                location: previousRange.location + selection.location - block.range.location,
                length: selection.length
            )
        )
    }

    /// Move Line Down: the lines the selection touches swap with the line below; the selection moves with them. `nil`
    /// on the last line (or the line before the empty line after a final line break).
    static func moveDown(in text: NSString, selection: NSRange) -> LineEdit? {
        let block = LineBlock(touching: selection, in: text)
        let end = NSMaxRange(block.range)
        guard block.endsWithBreak, end < text.length else {
            return nil
        }
        let next = LineBlock(touching: NSRange(location: end, length: 0), in: text)
        let nextLength = next.lines.joined().utf16.count + block.lineBreakLength
        return LineEdit(
            range: NSRange(location: block.range.location, length: NSMaxRange(next.range) - block.range.location),
            replacement: block.joined(next.lines + block.lines, trailingBreak: next.endsWithBreak),
            selection: NSRange(location: selection.location + nextLength, length: selection.length)
        )
    }
}
