import CoreKit

/// Parses `git grep --null -n --column` output. Pure.
///
/// With `--null` every separator after the path, the line number and the column is NUL, so each record is
/// `<path> NUL <line> NUL <column> NUL <text> LF`. The path ends at the first NUL (paths cannot contain NUL, but may
/// contain spaces, `:` and newlines); the text runs to the next LF (it cannot contain one, but may contain `:` and
/// even NUL). A record whose path is not valid UTF-8 is skipped (it could not be opened by a `String` path anyway).
///
/// Output cut at a byte limit (`isTruncated`) usually ends inside a record. Such a record always lacks its final LF,
/// so one of its fields is unterminated: that last, incomplete record is dropped instead of failing the parse.
enum GitGrepOutputParser {
    static let fieldTerminator: UInt8 = 0
    static let lineFeed = UInt8(ascii: "\n")
    static let carriageReturn = UInt8(ascii: "\r")

    /// - Parameter isTruncated: the output was cut; an unterminated last record is dropped, not an error.
    static func records(_ output: [UInt8], isTruncated: Bool = false) throws(GitError) -> [GitGrepRecord] {
        var records: [GitGrepRecord] = []
        var position = output.startIndex
        while position < output.endIndex {
            guard let ends = fieldEnds(in: output, from: position) else {
                if isTruncated {
                    break
                }
                throw .parseFailed(detail: "grep record: unterminated field")
            }
            let line = try number(output[ends.path + 1 ..< ends.line])
            let column = try number(output[ends.line + 1 ..< ends.column])
            var textBytes = output[ends.column + 1 ..< ends.text]
            if textBytes.last == carriageReturn {
                textBytes = textBytes.dropLast()
            }
            if let path = String(bytes: output[position ..< ends.path], encoding: .utf8), !path.isEmpty {
                let text = String(decoding: textBytes, as: UTF8.self)
                records.append(GitGrepRecord(path: path, line: line, byteColumn: column, text: text))
            }
            position = ends.text + 1
        }
        return records
    }

    /// The indices of the record's four terminators, or `nil` when one is missing.
    private static func fieldEnds(
        in output: [UInt8],
        from start: Int
    ) -> (path: Int, line: Int, column: Int, text: Int)? {
        guard let path = terminator(fieldTerminator, in: output, from: start),
              let line = terminator(fieldTerminator, in: output, from: path + 1),
              let column = terminator(fieldTerminator, in: output, from: line + 1),
              let text = terminator(lineFeed, in: output, from: column + 1)
        else { return nil }
        return (path, line, column, text)
    }

    private static func terminator(_ byte: UInt8, in output: [UInt8], from start: Int) -> Int? {
        guard start <= output.endIndex else { return nil }
        return output[start...].firstIndex(of: byte)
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
