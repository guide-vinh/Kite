import Foundation
@testable import ProcessKit

/// Invented transcript lines for the chat tests, built as JSON objects (no real transcript content).
enum ChatLines {
    /// A real 3×2 PNG.
    static let pngBase64 = "iVBORw0KGgoAAAANSUhEUgAAAAMAAAACCAIAAAASFvFNAAAAEElEQVR4nGP4z8AAQQxwFgBB0gX7h/C5SAAAAABJRU5ErkJggg=="
    /// A real 7×5 JPEG with EXIF and other segments before its start-of-frame.
    static let jpegBase64 = [
        "/9j/4AAQSkZJRgABAQAASABIAAD/4QBMRXhpZgAATU0AKgAAAAgAAYdpAAQAAAABAAAAGgAAAAAAA6ABAAMAAAABAAEAAKAC",
        "AAQAAAABAAAAB6ADAAQAAAABAAAABQAAAAD/7QA4UGhvdG9zaG9wIDMuMAA4QklNBAQAAAAAAAA4QklNBCUAAAAAABDUHYzZ",
        "jwCyBOmACZjs+EJ+/8AAEQgABQAHAwEiAAIRAQMRAf/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//EALUQAAIB",
        "AwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJDNicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNE",
        "RUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfI",
        "ycrS09TV1tfY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYHCAkKC//EALURAAIB",
        "AgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQkjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpD",
        "REVGR0hJSlNUVVZXWFlaY2RlZmdoaWpzdHV2d3h5eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXG",
        "x8jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX29/j5+v/bAEMAAgICAgICAwICAwUDAwMFBgUFBQUGCAYGBgYGCAoICAgICAgK",
        "CgoKCgoKCgwMDAwMDA4ODg4ODw8PDw8PDw8PD//bAEMBAgICBAQEBwQEBxALCQsQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQ",
        "EBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEP/dAAQAAf/aAAwDAQACEQMRAD8A+L6KKK/lM/38P//Z",
    ].joined()

    static func json(_ object: [String: Any]) -> String {
        // The objects are built in the tests from literals, so serialization cannot fail.
        let data = (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }

    static func user(_ uuid: String, parent: String?, content: Any, extra: [String: Any] = [:]) -> String {
        var object: [String: Any] = [
            "type": "user", "uuid": uuid, "isSidechain": false, "timestamp": "2026-12-02T09:00:00.000Z",
            "message": ["role": "user", "content": content],
        ]
        object["parentUuid"] = parent ?? NSNull()
        return json(object.merging(extra) { $1 })
    }

    static func assistant(
        _ uuid: String, parent: String?, message: String, block: [String: Any], extra: [String: Any] = [:]
    ) -> String {
        var object: [String: Any] = [
            "type": "assistant", "uuid": uuid, "isSidechain": false,
            "message": ["id": message, "role": "assistant", "model": "claude-opus-5-5", "content": [block]],
        ]
        object["parentUuid"] = parent ?? NSNull()
        return json(object.merging(extra) { $1 })
    }

    static func system(_ uuid: String, parent: String?, subtype: String, extra: [String: Any] = [:]) -> String {
        var object: [String: Any] = ["type": "system", "uuid": uuid, "subtype": subtype]
        object["parentUuid"] = parent ?? NSNull()
        return json(object.merging(extra) { $1 })
    }

    static func text(_ text: String) -> [String: Any] {
        ["type": "text", "text": text]
    }

    static func toolUse(_ id: String, name: String, input: [String: Any]) -> [String: Any] {
        ["type": "tool_use", "id": id, "name": name, "input": input]
    }

    static func toolResult(_ id: String, content: Any, isError: Bool = false) -> [String: Any] {
        ["type": "tool_result", "tool_use_id": id, "content": content, "is_error": isError]
    }

    static func image(_ base64: String, mediaType: String) -> [String: Any] {
        ["type": "image", "source": ["type": "base64", "media_type": mediaType, "data": base64]]
    }

    /// The lines with the offsets they have in a file that holds them joined by newlines.
    static func lines(_ texts: [String], startingAt start: Int = 0) -> [ChatTranscriptLine] {
        var offset = start
        return texts.map { text in
            let bytes = Data(text.utf8)
            defer { offset += bytes.count + 1 }
            return ChatTranscriptLine(offset: offset, bytes: bytes)
        }
    }

    static func file(_ texts: [String]) -> Data {
        Data(texts.map { $0 + "\n" }.joined().utf8)
    }
}
