import Foundation

/// The image formats the editor area shows as an image (FR-EDIT-38) instead of the binary notice, by file extension
/// (any case). SVG is text and stays in the editor. A file with one of these extensions that does not decode falls
/// back to the text service's result (the binary notice).
enum ImagePreviewFormat: CaseIterable, Sendable {
    case png
    case jpeg
    case gif
    case heic
    case tiff
    case bmp
    case webp
    case ico

    /// The format `url`'s extension names, or `nil` for any other file.
    init?(url: URL) {
        switch url.pathExtension.lowercased() {
        case "png": self = .png
        case "jpg", "jpeg": self = .jpeg
        case "gif": self = .gif
        case "heic": self = .heic
        case "tif", "tiff": self = .tiff
        case "bmp": self = .bmp
        case "webp": self = .webp
        case "ico": self = .ico
        default: return nil
        }
    }
}
