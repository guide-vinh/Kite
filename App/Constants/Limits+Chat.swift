import CoreKit
import ProcessKit

/// Bounds of the Chat view (CHATVIEW, design §4, §5).
extension Limits {
    /// The most of a transcript the reader reads (its tail), for the "Showing the last 64 MB" notice.
    static let chatTranscriptShownBytes = ChatTranscriptLimits.chatTranscriptMaxBytes
    /// Row changes the Chat view keeps for its list to apply in place; a list further behind reloads.
    static let chatListJournalChanges = 512
    /// Decoded image thumbnails kept in memory at most (bytes of their pixels), least recently used dropped first.
    static let chatImageCacheBytes = 64 * 1024 * 1024
    /// Longest side, in pixels, a thumbnail is decoded at (`kCGImageSourceThumbnailMaxPixelSize`): twice the shown
    /// size for Retina at the largest text size.
    static let chatThumbnailMaxPixelSize = 640
    /// Images a chat row decodes: at most 10 MiB and 12 megapixels (a 4K screenshot). A file the agent wrote is decoded
    /// at full size by the image preview's decoder, so its pixels (48 MB at most) still fit `chatImageCacheBytes`.
    static let chatFileImages = ImageFileLimits(maxFileSize: 10 * 1024 * 1024, maxPixelCount: 12_000_000)
    /// An image opened from a chat row in the image viewer: the image preview's limits, decoded at full size.
    static let chatViewerImages = previewImages
    /// An expanded tool call shows at most this many lines of its input and of its result preview.
    static let chatToolInputLines = 40
    static let chatToolResultLines = 12
    /// "Show all" loads at most this many characters of a result into the row; the rest is cut with a notice.
    static let chatFullResultCharacters = 200_000
    /// An expanded Edit shows at most this many diff lines.
    static let chatPatchLines = 60
    /// Paths checked for links in one assistant text at most (each is a file system check, off the main actor).
    static let chatLinkCandidates = 64
    /// A pasted prompt longer than this many characters is cut in its bubble (the terminal has the whole text).
    static let chatPromptCharacters = 20000
    /// The most appended rows the Chat list inserts per turn of the main run loop (`ChatListController+Deferred`):
    /// measuring and drawing a row costs about 1–2 ms, so a turn stays inside the 16 ms append budget (design §7).
    static let chatRowsPerInsert = 6
    /// The Chat composer grows with its text up to this many lines, then scrolls (CHATSEND).
    static let chatComposerMaxLines = 8
    /// The largest image the composer takes, pasted or dropped (CHATIMAGE): the Chat's own image file limit, so a
    /// screenshot always fits and a huge file is refused at once with a message.
    static let chatImageMaxBytes = 10 * 1024 * 1024
    /// The longest side, in pixels, of a composer thumbnail's decoded picture (twice its largest shown size).
    static let chatImageThumbnailPixels = 128
}
