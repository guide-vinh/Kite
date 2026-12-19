import AppKit
import ImageIO
import UniformTypeIdentifiers

/// What a paste (⌘V) or a drop on the Chat composer adds as images (CHATIMAGE), read from its pasteboard:
/// - image files (Finder's ⌘C or a drag from Finder): each by its own path, never copied;
/// - else, when the pasteboard holds text, nothing: the text view pastes the text as before;
/// - else image data (a screenshot, a copied picture): PNG, JPEG, GIF or WebP as it is, TIFF or HEIC as PNG.
/// Each must pass `ChatImageIntake` (type and size). Nothing read is logged.
@MainActor
enum ChatImagePasteboardReader {
    enum Outcome: Equatable {
        /// No image: the text view handles the paste or drop.
        case notImages
        case images([ChatImageAttachment])
        case rejected(ChatComposerError)
    }

    /// The pasteboard types read as image data, in order: the four sent as they are, then the two turned into PNG.
    static let directTypes: [(NSPasteboard.PasteboardType, ChatImageFormat)] = ChatImageFormat.allCases.map {
        (NSPasteboard.PasteboardType($0.utType.identifier), $0)
    }

    static let convertedTypes: [NSPasteboard.PasteboardType] = [
        .tiff, NSPasteboard.PasteboardType(UTType.heic.identifier),
    ]

    /// Whether ⌘V has an image to add (the Paste item is enabled for an image alone, which the plain text view would
    /// not take).
    static func hasImage(_ pasteboard: NSPasteboard) -> Bool {
        pasteboard.availableType(from: directTypes.map(\.0) + convertedTypes) != nil || !imageFiles(pasteboard).isEmpty
    }

    static func read(_ pasteboard: NSPasteboard) -> Outcome {
        let files = imageFiles(pasteboard)
        if !files.isEmpty {
            return outcome(files.compactMap { ChatImageIntake.file($0, byteCount: fileSize($0)) })
        }
        if let text = pasteboard.string(forType: .string), !text.isEmpty {
            return .notImages
        }
        guard let (data, format) = imageData(pasteboard) else {
            return .notImages
        }
        return outcome([ChatImageIntake.pasted(data, format: format)])
    }

    private static func outcome(_ results: [Result<ChatImageAttachment.Source, ChatComposerError>]) -> Outcome {
        var images: [ChatImageAttachment] = []
        for result in results {
            switch result {
            case let .failure(error):
                return .rejected(error)
            case let .success(source):
                images.append(ChatImageAttachment(source: source, thumbnail: thumbnail(source)))
            }
        }
        return images.isEmpty ? .notImages : .images(images)
    }

    /// The file URLs on the pasteboard that look like images (other files are left to the text view).
    private static func imageFiles(_ pasteboard: NSPasteboard) -> [URL] {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL] ?? []
        return urls.filter(ChatImageFormat.isImageFile)
    }

    private static func fileSize(_ url: URL) -> Int? {
        // `try?`: an unreadable size makes the file refused as unsupported (`ChatImageIntake`).
        try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize
    }

    private static func imageData(_ pasteboard: NSPasteboard) -> (Data, ChatImageFormat)? {
        for (type, format) in directTypes {
            if let data = pasteboard.data(forType: type) {
                return (data, format)
            }
        }
        guard let type = pasteboard.availableType(from: convertedTypes), let data = pasteboard.data(forType: type),
              let png = NSBitmapImageRep(data: data)?.representation(using: .png, properties: [:])
        else { return nil }
        return (png, .png)
    }

    private static func thumbnail(_ source: ChatImageAttachment.Source) -> CGImage? {
        let imageSource: CGImageSource? = switch source {
        case let .file(file): CGImageSourceCreateWithURL(file as CFURL, nil)
        case let .pasted(data, _): CGImageSourceCreateWithData(data as CFData, nil)
        }
        guard let imageSource else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Limits.chatImageThumbnailPixels,
        ]
        return CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary)
    }
}
