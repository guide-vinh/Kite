/// A message's or a tool result's `content`: a plain string, or blocks.
enum ClaudeChatContent: Decodable, Sendable {
    case text(String)
    case blocks([ClaudeChatBlock])

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let text = try? container.decode(String.self) {
            self = .text(text)
        } else {
            // `try?`: content that is neither a string nor an array has nothing to show.
            self = .blocks((try? container.decode([ClaudeChatBlock].self)) ?? [])
        }
    }

    /// The text of a string content, or of its text blocks joined by a newline.
    var joinedText: String {
        switch self {
        case let .text(text):
            text
        case let .blocks(blocks):
            blocks.compactMap { block in
                if case let .text(text) = block {
                    return text
                }
                return nil
            }.joined(separator: "\n")
        }
    }

    var blockList: [ClaudeChatBlock] {
        switch self {
        case let .text(text): [.text(text)]
        case let .blocks(blocks): blocks
        }
    }
}
