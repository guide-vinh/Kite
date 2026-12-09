import CoreGraphics
import Foundation

/// One image in the Chat composer, sent with the next message (CHATIMAGE). A dropped or pasted file is sent by its own
/// path (never copied); pasted image data is written to a temp file only when the message is sent
/// (`ChatImageStoring`). The bytes are never logged.
struct ChatImageAttachment: Identifiable, Equatable, @unchecked Sendable {
    enum Source: Equatable, Sendable {
        /// A file the user dropped or pasted: its path goes into the message.
        case file(URL)
        /// Image data from the pasteboard (a screenshot, a copied picture), in a supported format.
        case pasted(Data, ChatImageFormat)
    }

    let id: UUID
    let source: Source
    /// A small picture for the composer's thumbnail; `nil` when the image could not be decoded (the name shows).
    /// `@unchecked Sendable`: a `CGImage` is immutable once made.
    let thumbnail: CGImage?

    init(id: UUID = UUID(), source: Source, thumbnail: CGImage?) {
        self.id = id
        self.source = source
        self.thumbnail = thumbnail
    }

    /// The file's name, for its VoiceOver label; `nil` for pasted data.
    var fileName: String? {
        if case let .file(url) = source {
            return url.lastPathComponent
        }
        return nil
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id && lhs.source == rhs.source
    }
}
