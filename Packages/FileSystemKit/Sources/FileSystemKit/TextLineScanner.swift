import CoreKit
import Foundation

/// Reads one file for Find in Files and reports its matching lines. Pure apart from reading the file.
///
/// Skipped (no matches): files over `maxFileBytes`, binary files — a NUL in the first `TextFileSniffing.sampleSize`
/// bytes or bytes that are not valid UTF-8 (the editor's rule) — and unreadable files. A UTF-8 byte order mark is
/// dropped. Lines end at `\n`; a `\r` before it is not part of the line.
struct TextLineScanner {
    private static let lineFeed = UInt8(ascii: "\n")
    private static let carriageReturn = UInt8(ascii: "\r")

    let locator: LineMatchLocator
    let maxFileBytes: Int
    let maxMatchesPerFile: Int

    func matches(in file: URL, relativePath: String) -> [ContentSearchMatch] {
        guard let bytes = readText(file) else { return [] }
        let body = bytes.starts(with: ByteOrderMark.utf8) ? bytes.dropFirst(ByteOrderMark.utf8.count) : bytes[...]
        guard let text = String(bytes: body, encoding: .utf8), locator.matchesAnywhere(in: text) else { return [] }
        var result: [ContentSearchMatch] = []
        var lineNumber = 0
        for rawLine in body.split(separator: Self.lineFeed, omittingEmptySubsequences: false) {
            lineNumber += 1
            let lineBytes = rawLine.last == Self.carriageReturn ? rawLine.dropLast() : rawLine
            let line = String(decoding: lineBytes, as: UTF8.self)
            let ranges = locator.ranges(in: line)
            guard let first = ranges.first else { continue }
            result.append(ContentSearchMatch(
                relativePath: relativePath, line: lineNumber, column: first.lowerBound + 1,
                lineText: line, matchRanges: ranges
            ))
            if result.count == maxMatchesPerFile {
                break
            }
        }
        return result
    }

    /// The file's bytes, or `nil` when it is too large, binary or unreadable.
    private func readText(_ file: URL) -> [UInt8]? {
        // `try?`: a file that vanished or cannot be read is simply not searched (like `git grep`).
        guard let size = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= maxFileBytes,
              let data = try? Data(contentsOf: file)
        else { return nil }
        let bytes = [UInt8](data)
        guard bytes.count <= maxFileBytes,
              !bytes.prefix(TextFileSniffing.sampleSize).contains(TextFileSniffing.nulByte)
        else { return nil }
        return bytes
    }
}
