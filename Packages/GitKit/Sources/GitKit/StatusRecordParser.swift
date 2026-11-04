import CoreKit

/// Parses the change records (`1`, `2`, `u`, `?`, `!`) of porcelain v2 output. Paths keep their raw bytes.
enum StatusRecordParser {
    typealias Bytes = ArraySlice<UInt8>

    /// `1 <XY> <sub> <mH> <mI> <mW> <hH> <hI> <path>`
    static func ordinary(_ entry: Bytes) throws(GitError) -> GitFileChange {
        let fields = try PorcelainV2Framing.fields(entry, count: PorcelainV2.ordinaryFieldCount)
        return try tracked(fields, kind: .ordinary, originalPath: nil)
    }

    /// `2 <XY> <sub> <mH> <mI> <mW> <hH> <hI> <X><score> <path>`, followed by the `<origPath>` entry.
    static func renamedOrCopied(_ entry: Bytes, originalPath: Bytes) throws(GitError) -> GitFileChange {
        let fields = try PorcelainV2Framing.fields(entry, count: PorcelainV2.renamedOrCopiedFieldCount)
        try StatusCodeParser.validateScore(fields[PorcelainV2.scoreFieldIndex])
        return try tracked(fields, kind: .renamedOrCopied, originalPath: Array(originalPath))
    }

    /// `u <XY> <sub> <m1> <m2> <m3> <mW> <h1> <h2> <h3> <path>`
    static func unmerged(_ entry: Bytes) throws(GitError) -> GitFileChange {
        let fields = try PorcelainV2Framing.fields(entry, count: PorcelainV2.unmergedFieldCount)
        return try tracked(fields, kind: .unmerged, originalPath: nil)
    }

    /// `? <path>` (untracked) or `! <path>` (ignored).
    static func pathOnly(_ entry: Bytes, kind: GitChangeKind, status: GitFileStatus) throws(GitError) -> GitFileChange {
        let fields = try PorcelainV2Framing.fields(entry, count: PorcelainV2.pathOnlyFieldCount)
        return try GitFileChange(
            pathBytes: path(fields),
            originalPathBytes: nil,
            indexStatus: status,
            worktreeStatus: status,
            kind: kind,
            isSubmodule: false
        )
    }

    private static func tracked(
        _ fields: [Bytes],
        kind: GitChangeKind,
        originalPath: [UInt8]?
    ) throws(GitError) -> GitFileChange {
        let statuses = try StatusCodeParser.statuses(fields[PorcelainV2.statusFieldIndex])
        return try GitFileChange(
            pathBytes: path(fields),
            originalPathBytes: originalPath,
            indexStatus: statuses.index,
            worktreeStatus: statuses.worktree,
            kind: kind,
            isSubmodule: StatusCodeParser.isSubmodule(fields[PorcelainV2.submoduleFieldIndex])
        )
    }

    /// The path is always the last field; `fields(_:count:)` guarantees it exists and is non-empty. Its raw bytes
    /// are kept as reported (they need not be valid UTF-8); `GitFileChange` derives the display string.
    private static func path(_ fields: [Bytes]) throws(GitError) -> [UInt8] {
        guard let last = fields.last else { throw .parseFailed(detail: "too few fields") }
        return Array(last)
    }
}
