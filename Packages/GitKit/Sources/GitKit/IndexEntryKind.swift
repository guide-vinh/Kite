import CoreKit

/// What `git ls-files --stage -z -- <path>` says about ONE path's index entries, as far as a hunk action cares.
/// Pure: parses only the mode and stage fields, never the object id or the path.
enum IndexEntryKind: Sendable, Equatable {
    /// No entry (an untracked file) or one ordinary stage-0 entry.
    case ordinary
    /// Conflict stages (1-3) are present: a merge in progress left the path unresolved.
    case conflicted
    /// A stage-0 gitlink (submodule).
    case submodule

    static let gitlinkMode = Array("160000".utf8)
    static let fieldSeparator = UInt8(ascii: " ")
    static let stagePathSeparator = UInt8(ascii: "\t")
    static let mergedStage = UInt8(ascii: "0")
    /// `<mode> SP <object> SP <stage> TAB <path>`: the stage is the third field.
    static let stageFieldIndex = 2

    static func parse(_ output: [UInt8]) throws(GitError) -> IndexEntryKind {
        var kind = IndexEntryKind.ordinary
        for entry in try PorcelainV2Framing.entries(output) {
            guard let tab = entry.firstIndex(of: stagePathSeparator) else {
                throw .parseFailed(detail: "ls-files stage entry without path")
            }
            let fields = entry[..<tab].split(separator: fieldSeparator, omittingEmptySubsequences: false)
            guard fields.count == stageFieldIndex + 1, fields[stageFieldIndex].count == 1 else {
                throw .parseFailed(detail: "ls-files stage entry fields")
            }
            if fields[stageFieldIndex].first != mergedStage {
                return .conflicted
            }
            if fields[0].elementsEqual(gitlinkMode) {
                kind = .submodule
            }
        }
        return kind
    }
}
