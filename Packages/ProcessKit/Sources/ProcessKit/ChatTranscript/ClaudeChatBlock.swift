/// One content block of a transcript message, for the Chat view. Never fails to decode: a block of an unknown type
/// (or a malformed one) becomes `.unsupported`.
indirect enum ClaudeChatBlock: Decodable, Sendable {
    case text(String)
    /// Only the thinking text's length is kept.
    case thinking(characterCount: Int, isRedacted: Bool)
    case toolUse(id: String, name: String, input: ClaudeChatToolInput)
    case toolResult(toolUseID: String, isError: Bool, content: ClaudeChatContent)
    case image(ClaudeChatImage)
    case unsupported(type: String)

    private enum CodingKeys: String, CodingKey {
        case type, text, thinking, id, name, input, content, source
        case toolUseID = "tool_use_id"
        case isError = "is_error"
    }

    init(from decoder: any Decoder) throws {
        // `try?`: a block that is not an object is shown as unsupported rather than losing the line.
        guard let container = try? decoder.container(keyedBy: CodingKeys.self) else {
            self = .unsupported(type: "")
            return
        }
        let type = container.lenient(String.self, forKey: .type) ?? ""
        self = Self.block(type: type, container) ?? .unsupported(type: type)
    }

    private static func block(type: String, _ container: KeyedDecodingContainer<CodingKeys>) -> Self? {
        switch type {
        case "text":
            return container.lenient(String.self, forKey: .text).map(text)
        case "thinking":
            let count = container.lenient(String.self, forKey: .thinking)?.count ?? 0
            return .thinking(characterCount: count, isRedacted: count == 0)
        case "redacted_thinking":
            return .thinking(characterCount: 0, isRedacted: true)
        case "tool_use":
            guard let id = container.lenient(String.self, forKey: .id) else {
                return nil
            }
            let input = container.lenient(ClaudeChatToolInput.self, forKey: .input) ?? ClaudeChatToolInput()
            return .toolUse(id: id, name: container.lenient(String.self, forKey: .name) ?? "", input: input)
        case "tool_result":
            guard let id = container.lenient(String.self, forKey: .toolUseID) else {
                return nil
            }
            let content = container.lenient(ClaudeChatContent.self, forKey: .content) ?? .blocks([])
            let isError = container.lenient(Bool.self, forKey: .isError) ?? false
            return .toolResult(toolUseID: id, isError: isError, content: content)
        case "image":
            return container.lenient(ClaudeChatImage.self, forKey: .source).map(image)
        default:
            return nil
        }
    }
}
