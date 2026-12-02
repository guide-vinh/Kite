import CoreKit
import Foundation

/// What the reader knows about an open transcript: the file's identity, how far it was read, the partial last line
/// and the items built so far.
struct ChatTranscriptState: Sendable {
    let inode: UInt64
    /// The next byte to read.
    private(set) var offset: Int
    private(set) var builder = ChatTranscriptBuilder()
    private var splitter: ChatLineSplitter

    /// Reading starts at `start`; when that is inside the file, from the line after it begins (the byte before is
    /// read too, so a line starting exactly at `start` is kept).
    init(inode: UInt64, start: Int) {
        self.inode = inode
        offset = max(start - 1, 0)
        splitter = ChatLineSplitter(offset: offset, startsInsideLine: start > 0)
    }

    /// Where the first whole line read starts.
    var firstLineOffset: Int? {
        splitter.firstLineOffset
    }

    /// Reads `[offset, end)` of `file` in chunks into the builder (the initial load: the caller emits a reset).
    mutating func load(
        _ file: borrowing ChatTranscriptFile,
        upTo end: Int,
        chunkBytes: Int
    ) throws(ChatTranscriptError) {
        while offset < end {
            let chunk = try file.read(at: offset, count: min(chunkBytes, end - offset))
            guard !chunk.isEmpty else {
                return
            }
            _ = builder.append(splitter.lines(adding: chunk))
            offset += chunk.count
        }
    }

    /// Adds bytes appended to the file and returns what changed.
    mutating func append(_ data: Data) -> ChatTranscriptDelta {
        offset += data.count
        return builder.append(splitter.lines(adding: data))
    }

    mutating func resetDelta(truncated: Bool) -> ChatTranscriptDelta {
        builder.resetDelta(truncatedBeforeOffset: truncated ? firstLineOffset : nil)
    }
}
