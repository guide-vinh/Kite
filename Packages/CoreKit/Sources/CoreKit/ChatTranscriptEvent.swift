/// What a `ChatTranscriptReading` stream delivers.
public enum ChatTranscriptEvent: Sendable, Equatable {
    /// Items changed.
    case delta(ChatTranscriptDelta)
    /// The file was deleted or renamed; the stream ends after this.
    case fileRemoved
    /// The file could not be read; the stream ends after this.
    case failed(ChatTranscriptError)
}
