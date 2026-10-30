import CoreKit

/// Parses `git grep --null -n --column` output. Pure.
///
/// With `--null` every separator after the path, the line number and the column is NUL, so each record is
/// `<path> NUL <line> NUL <column> NUL <text> LF`. The path ends at the first NUL (paths cannot contain NUL, but may
/// contain spaces, `:` and newlines); the text runs to the next LF (it cannot contain one, but may contain `:` and
/// even NUL). A record whose path is not valid UTF-8 is skipped (it could not be opened by a `String` path anyway).
enum GitGrepOutputParser {
    static let fieldTerminator: UInt8 = 0
    static let lineFeed = UInt8(ascii: "\n")
    static let carriageReturn = UInt8(ascii: "\r")

    static func records(_ output: [UInt8]) throws(GitError) -> [GitGrepRecord] {
        var records: [GitGrepRecord] = []
        var position = output.startIndex
        while position < output.endIndex {
            let pathEnd = try terminator(fieldTerminator, in: output, from: position, field: "path")
            let lineEnd = try terminator(fieldTerminator, in: output, from: pathEnd + 1, field: "line")
            let columnEnd = try terminator(fieldTerminator, in: output, from: lineEnd + 1, field: "column")
            let textEnd = try terminator(lineFeed, in: output, from: columnEnd + 1, field: "text")
            let line = try number(output[pathEnd + 1 ..< lineEnd])
            let column = try number(output[lineEnd + 1 ..< columnEnd])
            var textBytes = output[columnEnd + 1 ..< textEnd]
            if textBytes.last == carriageReturn {
                textBytes = textBytes.dropLast()
            }
            if let path = String(bytes: output[position ..< pathEnd], encoding: .utf8), !path.isEmpty {
                let text = String(decoding: textBytes, as: UTF8.self)
                records.append(GitGrepRecord(path: path, line: line, byteColumn: column, text: text))
            }
            position = textEnd + 1
        }
        return records
    }

    private static func terminator(
        _ byte: UInt8,
        in output: [UInt8],
        from start: Int,
        field: StaticString
    ) throws(GitError) -> Int {
        guard start <= output.endIndex, let index = output[start...].firstIndex(of: byte) else {
            throw .parseFailed(detail: "grep record: unterminated \(field)")
        }
        return index
    }

    /// A positive decimal number of ASCII digits.
    private static func number(_ bytes: ArraySlice<UInt8>) throws(GitError) -> Int {
        guard !bytes.isEmpty, bytes.allSatisfy({ $0 >= UInt8(ascii: "0") && $0 <= UInt8(ascii: "9") }),
              let text = String(bytes: bytes, encoding: .ascii), let value = Int(text), value > 0
        else {
            throw .parseFailed(detail: "grep record: number")
        }
        return value
    }
}
