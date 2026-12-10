import Foundation

/// Whether an image may join the Chat composer (CHATIMAGE): one of `ChatImageFormat`'s types and at most
/// `Limits.chatImageMaxBytes`. Pure; `ChatImagePasteboardReader` asks it for each file and each pasted image.
enum ChatImageIntake {
    /// A dropped or pasted file: `nil` when it is no image at all (the text view takes it as before), else its source
    /// or why it is refused. `byteCount` is the file's size (`nil`: unreadable, refused as unsupported).
    static func file(
        _ url: URL, byteCount: Int?, maxBytes: Int = Limits.chatImageMaxBytes
    ) -> Result<ChatImageAttachment.Source, ChatComposerError>? {
        guard url.isFileURL, ChatImageFormat.isImageFile(url) else {
            return nil
        }
        guard ChatImageFormat(fileURL: url) != nil, let byteCount else {
            return .failure(.imageUnsupported)
        }
        guard byteCount <= maxBytes else {
            return .failure(.imageTooLarge(maxBytes: maxBytes))
        }
        return .success(.file(url))
    }

    /// Pasted image data already in a supported format (a TIFF or HEIC was turned into PNG before).
    static func pasted(
        _ data: Data, format: ChatImageFormat, maxBytes: Int = Limits.chatImageMaxBytes
    ) -> Result<ChatImageAttachment.Source, ChatComposerError> {
        guard !data.isEmpty else {
            return .failure(.imageUnsupported)
        }
        guard data.count <= maxBytes else {
            return .failure(.imageTooLarge(maxBytes: maxBytes))
        }
        return .success(.pasted(data, format))
    }
}
