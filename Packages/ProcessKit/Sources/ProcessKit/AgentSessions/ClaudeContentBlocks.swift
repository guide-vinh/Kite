/// A message's `content`: the blocks when it is an array, empty when it is anything else (a user prompt is a plain
/// string, which is not decoded into any value).
struct ClaudeContentBlocks: Decodable, Sendable, Equatable {
    let blocks: [ClaudeContentBlock]

    init(blocks: [ClaudeContentBlock]) {
        self.blocks = blocks
    }

    init(from decoder: any Decoder) throws {
        // `try?`: a non-array content (a prompt string) means "no blocks"; the line itself stays usable.
        blocks = (try? decoder.singleValueContainer().decode([ClaudeContentBlock].self)) ?? []
    }
}
