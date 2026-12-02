import CoreKit
import Foundation

/// The initial load of a transcript (design §4): the newest `initialTailBytes` first, emitted as a `reset`, then the
/// last `maxBytes` (the whole file when smaller) as a second `reset`. Item ids are the same in both, so a view keeps
/// its position. Synchronous; the reader runs it off the main thread and off its actor.
struct ChatTranscriptLoader: Sendable {
    let sizes: ChatTranscriptReadSizes

    func load(_ url: URL, emit: (ChatTranscriptDelta) -> Void) -> Result<ChatTranscriptState, ChatTranscriptError> {
        do {
            let file = try ChatTranscriptFile(url)
            let size = file.size
            if size > sizes.initialTailBytes, sizes.initialTailBytes < sizes.maxBytes {
                var tail = ChatTranscriptState(inode: file.inode, start: size - sizes.initialTailBytes)
                try tail.load(file, upTo: size, chunkBytes: sizes.chunkBytes)
                emit(tail.resetDelta(truncated: true))
            }
            let start = max(size - sizes.maxBytes, 0)
            var full = ChatTranscriptState(inode: file.inode, start: start)
            try full.load(file, upTo: size, chunkBytes: sizes.chunkBytes)
            emit(full.resetDelta(truncated: start > 0))
            return .success(full)
        } catch {
            return .failure(error)
        }
    }
}
