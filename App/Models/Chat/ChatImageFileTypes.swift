import Foundation
import UniformTypeIdentifiers

/// Which files a chat row shows as an image thumbnail: by their extension's type (PNG, JPEG, GIF, HEIC, …).
enum ChatImageFileTypes {
    static func isImage(_ url: URL) -> Bool {
        guard let type = UTType(filenameExtension: url.pathExtension) else {
            return false
        }
        return type.conforms(to: .image) && !type.conforms(to: .svg) && !type.conforms(to: .pdf)
    }
}
