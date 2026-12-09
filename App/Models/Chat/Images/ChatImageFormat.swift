import UniformTypeIdentifiers

/// The image types the Chat composer sends to Claude Code (CHATIMAGE): the four the Claude API reads. A pasted TIFF or
/// HEIC (what some apps put on the pasteboard) is turned into PNG first; a dropped file of another type is refused, as
/// a dropped file is sent by its own path, never copied or converted.
enum ChatImageFormat: String, CaseIterable, Equatable, Sendable {
    case png
    case jpeg
    case gif
    case webp

    var utType: UTType {
        switch self {
        case .png: .png
        case .jpeg: .jpeg
        case .gif: .gif
        case .webp: .webP
        }
    }

    /// The extension of a pasted image's temp file.
    var fileExtension: String {
        utType.preferredFilenameExtension ?? rawValue
    }

    /// The format of a file or pasteboard type, `nil` when it is none of the four.
    init?(type: UTType) {
        guard let format = Self.allCases.first(where: { type.conforms(to: $0.utType) }) else {
            return nil
        }
        self = format
    }

    /// The format of a file by its extension, `nil` when it is none of the four.
    init?(fileURL: URL) {
        guard let type = UTType(filenameExtension: fileURL.pathExtension) else {
            return nil
        }
        self.init(type: type)
    }

    /// Whether a file looks like an image at all (by its extension): an image of an unsupported type is refused with a
    /// message, any other file is left to the text view.
    static func isImageFile(_ url: URL) -> Bool {
        UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true
    }
}
