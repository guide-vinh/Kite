import Foundation

/// A base64 image block's `source`, without its pixels: its type, decoded size and header pixel size. The base64
/// text is dropped once these are read; the bytes are read again on demand by reference.
struct ClaudeChatImage: Decodable, Sendable, Equatable {
    let mediaType: String
    let byteCount: Int
    let pixelSize: ImageHeaderPixelSize?

    private enum CodingKeys: String, CodingKey {
        case type, data
        case mediaType = "media_type"
    }

    init(mediaType: String, byteCount: Int, pixelSize: ImageHeaderPixelSize?) {
        self.mediaType = mediaType
        self.byteCount = byteCount
        self.pixelSize = pixelSize
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard container.lenient(String.self, forKey: .type) == "base64",
              let data = container.lenient(String.self, forKey: .data)
        else {
            throw DecodingError.dataCorruptedError(
                forKey: .data, in: container, debugDescription: "not a base64 image source"
            )
        }
        mediaType = container.lenient(String.self, forKey: .mediaType) ?? ""
        byteCount = Self.decodedByteCount(ofBase64: data)
        pixelSize = Self.headerPixelSize(ofBase64: data)
    }

    /// The decoded size of a base64 text: 3 bytes per 4 characters, less the padding.
    static func decodedByteCount(ofBase64 text: String) -> Int {
        let utf8 = text.utf8
        let padding = utf8.reversed().prefix(2).prefix { $0 == UInt8(ascii: "=") }.count
        return utf8.count / 4 * 3 - padding
    }

    /// The pixel size from the start of the image, decoding only `ChatTranscriptLimits.imageHeaderBase64Characters`.
    static func headerPixelSize(ofBase64 text: String) -> ImageHeaderPixelSize? {
        let prefixLength = min(text.utf8.count, ChatTranscriptLimits.imageHeaderBase64Characters) / 4 * 4
        guard let head = Data(base64Encoded: Data(text.utf8.prefix(prefixLength))) else {
            return nil
        }
        return ImageHeaderPixelSize(header: head)
    }
}
