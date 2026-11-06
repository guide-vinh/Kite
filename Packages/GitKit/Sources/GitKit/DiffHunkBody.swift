import CoreKit

/// Reads one hunk's body, consumed BY THE COUNTS of its header, never by guessing from prefixes (a deleted line
/// `-- x` or an added line `++ y` is just a line).
///
/// - ` ` context, `-` deletion, `+` addition; an EMPTY line is a context line (`diff.suppressBlankEmpty`);
/// - `\` is the "No newline at end of file" marker for the previous line (it is not counted);
/// - a trailing `\r` is removed from the text and recorded in `hasCarriageReturn`.
struct DiffHunkBody {
    typealias Bytes = ArraySlice<UInt8>

    static let contextPrefix = UInt8(ascii: " ")
    static let deletionPrefix = UInt8(ascii: "-")
    static let additionPrefix = UInt8(ascii: "+")
    static let noNewlineMarkerPrefix = UInt8(ascii: "\\")
    static let carriageReturn = UInt8(ascii: "\r")

    private var oldRemaining: Int
    private var newRemaining: Int
    private var oldLine: Int
    private var newLine: Int
    private(set) var lines: [GitDiffLine] = []

    init(header: DiffHunkHeader) {
        oldRemaining = header.oldCount
        newRemaining = header.newCount
        oldLine = header.oldStart
        newLine = header.newStart
    }

    /// Reads lines from `source` starting at `index` (advanced past the hunk, including a final marker line).
    static func read(_ header: DiffHunkHeader, from source: [Bytes], index: inout Int) throws(GitError) -> GitDiffHunk {
        var body = DiffHunkBody(header: header)
        while body.oldRemaining > 0 || body.newRemaining > 0 {
            guard index < source.endIndex else { throw .parseFailed(detail: "hunk shorter than its counts") }
            try body.consume(source[index])
            index += 1
        }
        if index < source.endIndex, source[index].first == noNewlineMarkerPrefix {
            try body.markMissingFinalNewline()
            index += 1
        }
        return GitDiffHunk(
            oldStart: header.oldStart, oldCount: header.oldCount, newStart: header.newStart,
            newCount: header.newCount, heading: header.heading, lines: body.lines
        )
    }

    private mutating func consume(_ line: Bytes) throws(GitError) {
        switch line.first {
        case nil, Self.contextPrefix:
            guard oldRemaining > 0, newRemaining > 0 else { throw .parseFailed(detail: "hunk context over count") }
            append(.context, line, old: oldLine, new: newLine)
            oldLine += 1
            newLine += 1
            oldRemaining -= 1
            newRemaining -= 1
        case Self.deletionPrefix:
            guard oldRemaining > 0 else { throw .parseFailed(detail: "hunk deletion over count") }
            append(.deletion, line, old: oldLine, new: nil)
            oldLine += 1
            oldRemaining -= 1
        case Self.additionPrefix:
            guard newRemaining > 0 else { throw .parseFailed(detail: "hunk addition over count") }
            append(.addition, line, old: nil, new: newLine)
            newLine += 1
            newRemaining -= 1
        case Self.noNewlineMarkerPrefix:
            try markMissingFinalNewline()
        default:
            throw .parseFailed(detail: "unknown hunk line")
        }
    }

    private mutating func append(_ kind: GitDiffLineKind, _ line: Bytes, old: Int?, new: Int?) {
        var content = line.dropFirst()
        let hasCarriageReturn = content.last == Self.carriageReturn
        if hasCarriageReturn {
            content = content.dropLast()
        }
        lines.append(GitDiffLine(
            kind: kind, text: String(decoding: content, as: UTF8.self), oldLineNumber: old, newLineNumber: new,
            hasCarriageReturn: hasCarriageReturn
        ))
    }

    private mutating func markMissingFinalNewline() throws(GitError) {
        guard let last = lines.indices.last, !lines[last].isMissingFinalNewline else {
            throw .parseFailed(detail: "misplaced no-newline marker")
        }
        lines[last].isMissingFinalNewline = true
    }
}
