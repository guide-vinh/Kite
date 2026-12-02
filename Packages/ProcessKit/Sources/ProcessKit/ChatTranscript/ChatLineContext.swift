import CoreKit

/// A decoded line with where it is in the file: the source of item ids and content references.
struct ChatLineContext {
    let line: ClaudeChatLine
    let offset: Int
    let length: Int

    /// The line's uuid, else its offset: the key of the items it creates.
    var key: String {
        line.uuid ?? "@\(offset)"
    }

    func reference(_ blockPath: [Int]) -> ChatContentRef {
        ChatContentRef(lineOffset: offset, lineLength: length, blockPath: blockPath)
    }

    func imageRef(_ image: ClaudeChatImage, blockPath: [Int]) -> ChatImageRef {
        ChatImageRef(
            location: reference(blockPath), mediaType: image.mediaType, byteCount: image.byteCount,
            pixelWidth: image.pixelSize?.width, pixelHeight: image.pixelSize?.height
        )
    }
}
