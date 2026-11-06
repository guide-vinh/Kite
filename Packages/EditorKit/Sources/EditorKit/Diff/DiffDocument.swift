/// A file's diff, laid out for both view styles. Built off the main thread (`DiffRowBuilder`).
public struct DiffDocument: Sendable, Equatable {
    public let unified: DiffColumn
    /// The split view's left column: removed lines, context, and fillers opposite unpaired additions.
    public let splitOld: DiffColumn
    /// The split view's right column.
    public let splitNew: DiffColumn
    public let stats: DiffStats

    public init(unified: DiffColumn, splitOld: DiffColumn, splitNew: DiffColumn, stats: DiffStats) {
        self.unified = unified
        self.splitOld = splitOld
        self.splitNew = splitNew
        self.stats = stats
    }
}
