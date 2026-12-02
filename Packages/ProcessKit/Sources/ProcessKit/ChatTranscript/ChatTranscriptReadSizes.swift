/// The byte sizes the transcript reader works with; `standard` in the app, smaller ones in tests.
public struct ChatTranscriptReadSizes: Sendable, Equatable {
    /// Parsed first, so the newest items show before the whole file is read.
    public let initialTailBytes: Int
    /// At most this many bytes from the end of the file are read.
    public let maxBytes: Int
    /// Bytes per read.
    public let chunkBytes: Int

    public init(initialTailBytes: Int, maxBytes: Int, chunkBytes: Int) {
        self.initialTailBytes = initialTailBytes
        self.maxBytes = maxBytes
        self.chunkBytes = chunkBytes
    }

    public static let standard = ChatTranscriptReadSizes(
        initialTailBytes: ChatTranscriptLimits.initialTailBytes,
        maxBytes: ChatTranscriptLimits.chatTranscriptMaxBytes,
        chunkBytes: ChatTranscriptLimits.readChunkBytes
    )
}
