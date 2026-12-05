import CoreKit
import EditorKit

/// Everything a diff tab shows, as one value built off the main thread.
struct DiffContent: Sendable, Equatable {
    var body: DiffBody
    var notes: [DiffNote] = []
    /// The header's "+24 −2"; `nil` when there are no lines to count.
    var stats: DiffStats?
    /// The old path of a rename, for "Old.swift → Renamed.swift".
    var renamedFrom: String?
    /// A conflicted file's `<<<<<<<` … `>>>>>>>` regions still in its content; Mark resolved waits for 0 (UX2-42).
    var remainingConflicts = 0
    /// The parsed diff the lines were built from (hunk actions need it); `nil` for every other body.
    var fileDiff: GitFileDiff?

    static let loading = DiffContent(body: .loading)

    var document: DiffDocument? {
        if case let .lines(document) = body {
            return document
        }
        return nil
    }
}
