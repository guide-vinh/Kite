/// A user line's `toolUseResult`, only the two fields the Chat view uses: an Edit's `structuredPatch` and a Bash
/// call's `interrupted`. Every other field (stdout, file contents, …) is not declared, so it is not decoded. A
/// string `toolUseResult` (an error text) decodes to neither.
struct ClaudeChatToolUseResult: Decodable, Sendable {
    let structuredPatch: [ClaudeChatPatchHunk]?
    let interrupted: Bool?

    private enum CodingKeys: String, CodingKey {
        case structuredPatch, interrupted
    }

    init(from decoder: any Decoder) throws {
        // `try?`: a non-object `toolUseResult` carries neither field.
        let container = try? decoder.container(keyedBy: CodingKeys.self)
        structuredPatch = container?.lenient([ClaudeChatPatchHunk].self, forKey: .structuredPatch)
        interrupted = container?.lenient(Bool.self, forKey: .interrupted)
    }
}
