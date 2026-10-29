import CoreKit

/// Parses the change records (`1`, `2`, `u`, `?`, `!`) of porcelain v2 output.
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
        let original = try PorcelainV2Framing.string(originalPath)
        return try tracked(fields, kind: .renamedOrCopied, originalPath: original)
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
            path: path(fields),
            originalPath: nil,
            indexStatus: status,
            worktreeStatus: status,
            kind: kind,
            isSubmodule: false
        )
    }

    private static func tracked(
        _ fields: [Bytes],
        kind: GitChangeKind,
        originalPath: String?
    ) throws(GitError) -> GitFileChange {
        let statuses = try StatusCodeParser.statuses(fields[PorcelainV2.statusFieldIndex])
        return try GitFileChange(
            path: path(fields),
            originalPath: originalPath,
            indexStatus: statuses.index,
            worktreeStatus: statuses.worktree,
            kind: kind,
            isSubmodule: StatusCodeParser.isSubmodule(fields[PorcelainV2.submoduleFieldIndex])
        )
    }

    /// The path is always the last field; `fields(_:count:)` guarantees it exists and is non-empty.
    private static func path(_ fields: [Bytes]) throws(GitError) -> String {
        guard let last = fields.last else { throw .parseFailed(detail: "too few fields") }
        return try PorcelainV2Framing.string(last)
    }
}
