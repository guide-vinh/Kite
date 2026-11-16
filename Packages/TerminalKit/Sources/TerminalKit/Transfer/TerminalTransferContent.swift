import AppKit
import UniformTypeIdentifiers

/// What a paste (⌘V) or a drop on a terminal carries, read from its pasteboard (brief 50-peer-x3b, W2 and A8). Never
/// logged.
///
/// - A paste: file URLs first (Finder's ⌘C on a file also puts the file's name as text, which must not win), then
///   text (text always wins over an image, as before), then an image with nothing else.
/// - A drop: file URLs, then text. An image alone is not a drop the terminal takes (no highlight).
enum TerminalTransferContent: Equatable {
    /// The full paths of these file URLs, shell-escaped (`TerminalShellEscaping`).
    case fileURLs([URL])
    case text(String)
    /// Only image data (a screenshot, a copied picture), no file URL and no text.
    case image

    /// The types a terminal view registers for drops.
    static let dropTypes: [NSPasteboard.PasteboardType] = [.fileURL, .string]
    /// The image types a paste looks for when there is neither a file URL nor text.
    static let imageTypes: [NSPasteboard.PasteboardType] = [
        .png, .tiff, NSPasteboard.PasteboardType(UTType.jpeg.identifier),
        NSPasteboard.PasteboardType(UTType.heic.identifier), NSPasteboard.PasteboardType(UTType.gif.identifier),
    ]

    /// What ⌘V pastes from `pasteboard`; `nil` when it holds nothing a terminal can paste.
    static func pasted(from pasteboard: NSPasteboard) -> TerminalTransferContent? {
        if let dropped = dropped(from: pasteboard) {
            return dropped
        }
        return pasteboard.availableType(from: imageTypes) == nil ? nil : .image
    }

    /// What a drop with `pasteboard` types; `nil` when it holds neither a file URL nor text.
    static func dropped(from pasteboard: NSPasteboard) -> TerminalTransferContent? {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL] ?? []
        if !urls.isEmpty {
            return .fileURLs(urls)
        }
        if let text = pasteboard.string(forType: .string), !text.isEmpty {
            return .text(text)
        }
        return nil
    }

    /// The text typed at the cursor: the escaped paths with a trailing space, or the text as it is; `nil` for an image.
    var typedText: String? {
        switch self {
        case let .fileURLs(urls): TerminalShellEscaping.text(forFileURLs: urls)
        case let .text(text): text
        case .image: nil
        }
    }

    /// Whether a paste of this content is a file paste (sent as a paste through the session's insert path).
    var isFileURLs: Bool {
        if case .fileURLs = self {
            return true
        }
        return false
    }
}
