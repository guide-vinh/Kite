import Foundation

/// Splits bytes read from a transcript into whole lines with their file offsets, keeping a trailing partial line
/// (Claude Code may be writing it) for the next read. Pure.
struct ChatLineSplitter: Sendable {
    /// The bytes after the last newline so far, and where they start.
    private(set) var pending = Data()
    private(set) var pendingOffset: Int
    /// True until the first newline when reading starts inside a line: those bytes are dropped.
    private var dropsUntilNewline: Bool
    /// Where the first whole line starts; nil while the first newline has not been read.
    private(set) var firstLineOffset: Int?

    private static let newline = UInt8(ascii: "\n")

    /// `offset` is where the first byte given will be; `startsInsideLine` when that is not a line start.
    init(offset: Int, startsInsideLine: Bool) {
        pendingOffset = offset
        dropsUntilNewline = startsInsideLine
        firstLineOffset = startsInsideLine ? nil : offset
    }

    /// The whole lines completed by `chunk` (the bytes following everything given before). Empty lines are dropped.
    mutating func lines(adding chunk: Data) -> [ChatTranscriptLine] {
        var data = chunk
        var offset = pendingOffset + pending.count
        if dropsUntilNewline {
            guard let newline = data.firstIndex(of: Self.newline) else {
                pendingOffset += chunk.count
                return []
            }
            dropsUntilNewline = false
            offset += newline + 1 - data.startIndex
            data = data[(newline + 1)...]
            pendingOffset = offset
            firstLineOffset = offset
        }
        return complete(data)
    }

    private mutating func complete(_ data: Data) -> [ChatTranscriptLine] {
        guard let lastNewline = data.lastIndex(of: Self.newline) else {
            pending.append(data)
            return []
        }
        var buffer = pending
        buffer.append(data[..<lastNewline])
        var lines: [ChatTranscriptLine] = []
        var offset = pendingOffset
        for piece in buffer.split(separator: Self.newline, omittingEmptySubsequences: false) {
            if !piece.isEmpty {
                lines.append(ChatTranscriptLine(offset: offset, bytes: Data(piece)))
            }
            offset += piece.count + 1
        }
        pending = Data(data[(lastNewline + 1)...])
        pendingOffset = offset
        return lines
    }
}
