/// Named sizes of the Chat view's transcript reader (CHATVIEW).
public enum ChatTranscriptLimits {
    /// The newest bytes parsed first, so the bottom of the chat shows before the whole file is read (design §4).
    public static let initialTailBytes = 2 * 1024 * 1024
    /// At most this many bytes from the end of a transcript are read; a transcript can reach 337 MB (design §1).
    public static let chatTranscriptMaxBytes = 64 * 1024 * 1024
    /// Bytes per read while loading a transcript.
    public static let readChunkBytes = 1024 * 1024
    /// Lines of a tool result kept as its preview.
    public static let toolResultPreviewMaxLines = 20
    /// Characters of a tool result kept as its preview.
    public static let toolResultPreviewMaxCharacters = 2000
    /// Characters of a tool call's one-line summary.
    public static let toolSummaryMaxCharacters = 200
    /// Lines of an Edit's structured patch kept for its diff.
    public static let editPatchMaxLines = 400
    /// Base64 characters decoded to find an image's pixel size (a multiple of 4). A JPEG's SOF can follow a large EXIF
    /// block; 64 Ki characters is 48 KiB of image.
    public static let imageHeaderBase64Characters = 64 * 1024
    /// Lines walked up from the newest line to find where a rewind branched off.
    public static let rewindSearchMaxLines = 100_000
}
