import Foundation

/// Finds one content block in a transcript line read again by its `ChatContentRef` (an image's base64 data, a tool
/// result's text). Pure; nil when the line no longer holds such a block there.
enum ChatContentLookup {
    static func imageData(in line: Data, at blockPath: [Int]) -> Data? {
        guard let block = block(in: line, at: blockPath), block["type"] as? String == "image",
              let source = block["source"] as? [String: Any], let base64 = source["data"] as? String
        else {
            return nil
        }
        return Data(base64Encoded: base64)
    }

    static func toolResultText(in line: Data, at blockPath: [Int]) -> String? {
        guard let block = block(in: line, at: blockPath), block["type"] as? String == "tool_result" else {
            return nil
        }
        if let text = block["content"] as? String {
            return text
        }
        let blocks = block["content"] as? [[String: Any]] ?? []
        return blocks.compactMap { $0["type"] as? String == "text" ? $0["text"] as? String : nil }
            .joined(separator: "\n")
    }

    /// A `tool_use` block's `input` as pretty-printed JSON with sorted keys (`{}` when it has none).
    static func toolInputText(in line: Data, at blockPath: [Int]) -> String? {
        guard let block = block(in: line, at: blockPath), block["type"] as? String == "tool_use" else {
            return nil
        }
        let input = block["input"] ?? [String: Any]()
        guard JSONSerialization.isValidJSONObject(input),
              // `try?`: an input that cannot be written back as JSON is reported as unavailable by the caller.
              let data = try? JSONSerialization.data(
                  withJSONObject: input, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
              )
        else {
            return nil
        }
        return String(decoding: data, as: UTF8.self)
    }

    /// `message.content[path[0]]`, then `content[path[1]]` inside it, and so on.
    private static func block(in line: Data, at blockPath: [Int]) -> [String: Any]? {
        // `try?`: a line that no longer parses means the referenced content is gone (reported by the caller).
        guard let object = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any],
              let message = object["message"] as? [String: Any], !blockPath.isEmpty
        else {
            return nil
        }
        var blocks = message["content"] as? [[String: Any]]
        var found: [String: Any]?
        for index in blockPath {
            guard let list = blocks, list.indices.contains(index) else {
                return nil
            }
            found = list[index]
            blocks = list[index]["content"] as? [[String: Any]]
        }
        return found
    }
}
