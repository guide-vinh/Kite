/// A transcript line's `message`: its id (shared by the lines of one assistant turn) and its content.
struct ClaudeChatMessage: Decodable, Sendable {
    let id: String?
    let content: ClaudeChatContent

    enum CodingKeys: String, CodingKey {
        case id, content
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = container.lenient(String.self, forKey: .id)
        content = container.lenient(ClaudeChatContent.self, forKey: .content) ?? .blocks([])
    }
}
