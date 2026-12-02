/// One hunk of an Edit's `structuredPatch`.
struct ClaudeChatPatchHunk: Decodable, Sendable, Equatable {
    let oldStart: Int
    let oldLines: Int
    let newStart: Int
    let newLines: Int
    let lines: [String]
}
