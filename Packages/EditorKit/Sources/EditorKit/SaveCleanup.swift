import CoreKit

/// The optional clean-up of a document's text on save (pure): remove trailing spaces and tabs on every line, and end
/// the text with one line break.
///
/// Works on the buffer's text: `\n` breaks for an LF, CRLF or CR file (the file service converts them back on write),
/// the file's own breaks for a mixed file. `\r\n`, `\r` and `\n` all end a line, so a mixed file is trimmed on every
/// line too. The added line break is `\n`, or for a mixed file the first break in the text [design choice: the
/// first, not the most frequent, so the choice is cheap and predictable]. Text that is empty (also after trimming)
/// gets no line break: an empty file stays empty.
public enum SaveCleanup {
    /// `text` cleaned up as `options` say; `lineEnding` is how the file stores its line breaks.
    public static func apply(to text: String, options: SaveCleanupOptions, lineEnding: LineEnding) -> String {
        var units = Array(text.utf16)
        if options.trimsTrailingWhitespace {
            units = trimmingTrailingWhitespace(units)
        }
        if options.ensuresFinalNewline, let last = units.last, last != CodeUnit.lineFeed,
           last != CodeUnit.carriageReturn
        {
            units.append(contentsOf: finalBreak(in: units, lineEnding: lineEnding))
        }
        return String(utf16CodeUnits: units, count: units.count)
    }

    private static func trimmingTrailingWhitespace(_ units: [UInt16]) -> [UInt16] {
        var result: [UInt16] = []
        result.reserveCapacity(units.count)
        var pending: [UInt16] = []
        for unit in units {
            switch unit {
            case CodeUnit.space, CodeUnit.tab:
                pending.append(unit)
            case CodeUnit.lineFeed, CodeUnit.carriageReturn:
                pending.removeAll(keepingCapacity: true)
                result.append(unit)
            default:
                result.append(contentsOf: pending)
                pending.removeAll(keepingCapacity: true)
                result.append(unit)
            }
        }
        return result
    }

    /// The break to add: `\n` in the buffer of a single-ending file, the first break of a mixed one.
    private static func finalBreak(in units: [UInt16], lineEnding: LineEnding) -> [UInt16] {
        guard lineEnding == .mixed, let index = units.firstIndex(where: {
            $0 == CodeUnit.lineFeed || $0 == CodeUnit.carriageReturn
        }), units[index] == CodeUnit.carriageReturn else {
            return [CodeUnit.lineFeed]
        }
        let isCRLF = index + 1 < units.count && units[index + 1] == CodeUnit.lineFeed
        return isCRLF ? [CodeUnit.carriageReturn, CodeUnit.lineFeed] : [CodeUnit.carriageReturn]
    }
}
