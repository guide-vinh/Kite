import Foundation
@testable import ProcessKit
import Testing

/// The pure parts of the content decoder: the top-level type scan and the image header size.
struct ChatLineParsingTests {
    @Test(arguments: [
        (#"{"type":"user","message":{"content":[{"type":"text"}]}}"#, "user"),
        (#"{"parentUuid":"p","message":{"type":"x","content":[{"type":"tool_use"}]},"type":"assistant"}"#, "assistant"),
        (#"{ "a" : "\"type\":\"attachment\"" , "type" : "system" }"#, "system"),
        (#"{"list":["type","x"],"nested":{"type":"inner"},"type":"api-request"}"#, "api-request"),
        (#"{"typeX":"a","xtype":"b","type":"ai-title"}"#, "ai-title"),
    ])
    func findsTheTopLevelType(line: String, type: String) {
        #expect(ClaudeChatLineType.of(Data(line.utf8)) == type)
    }

    @Test(arguments: [
        #"{"message":{"type":"user"}}"#, #"{"type":1}"#, "", "plain", #"["type","user"]"#, #"{"type":"unterminated"#,
    ])
    func noTopLevelStringTypeIsNil(line: String) {
        #expect(ClaudeChatLineType.of(Data(line.utf8)) == nil)
    }

    @Test func linesAreClassifiedByType() {
        #expect(ClaudeChatLineKind(type: "assistant") == .decoded)
        #expect(ClaudeChatLineKind(type: "api-request-shape") == .skipped)
        #expect(ClaudeChatLineKind(type: "file-history-delta") == .skipped)
        #expect(ClaudeChatLineKind(type: "attachment") == .skipped)
        #expect(ClaudeChatLineKind(type: "hologram") == .unknown("hologram"))
        #expect(ClaudeChatLineKind(type: nil) == .malformed)
    }

    @Test func pngAndJpegHeadersGiveTheirSize() throws {
        let png = try #require(Data(base64Encoded: ChatLines.pngBase64))
        let jpeg = try #require(Data(base64Encoded: ChatLines.jpegBase64))
        #expect(ImageHeaderPixelSize(header: png) == ImageHeaderPixelSize(width: 3, height: 2))
        #expect(ImageHeaderPixelSize(header: jpeg) == ImageHeaderPixelSize(width: 7, height: 5))
        #expect(ClaudeChatImage.headerPixelSize(ofBase64: ChatLines.jpegBase64) == ImageHeaderPixelSize(
            width: 7,
            height: 5
        ))
    }

    @Test func otherOrCutHeadersHaveNoSize() throws {
        let png = try #require(Data(base64Encoded: ChatLines.pngBase64))
        let jpeg = try #require(Data(base64Encoded: ChatLines.jpegBase64))
        #expect(ImageHeaderPixelSize(header: png.prefix(20)) == nil)
        #expect(ImageHeaderPixelSize(header: jpeg.prefix(120)) == nil, "the SOF is past the EXIF block")
        #expect(ImageHeaderPixelSize(header: Data("GIF89a......".utf8)) == nil)
        #expect(ImageHeaderPixelSize(header: Data()) == nil)
        #expect(ClaudeChatImage.headerPixelSize(ofBase64: "not base64!") == nil)
    }

    @Test func theByteCountComesFromTheBase64Length() throws {
        for text in [ChatLines.pngBase64, ChatLines.jpegBase64, "QQ==", "QUI=", "QUJD"] {
            #expect(try ClaudeChatImage.decodedByteCount(ofBase64: text) == #require(Data(base64Encoded: text)).count)
        }
    }

    @Test(arguments: [
        ("a\nb\nc\nd", 2, 100, "a\nb", true),
        ("abcdef", 5, 3, "abc…", true),
        ("a\nb", 2, 3, "a\nb", false),
        ("", 2, 3, "", false),
    ])
    func previewsAreCappedByLinesAndCharacters(text: String, lines: Int, characters: Int, preview: String, cut: Bool) {
        let result = ChatTextPreview(text, maxLines: lines, maxCharacters: characters)
        #expect(result.text == preview)
        #expect(result.isTruncated == cut)
    }
}
