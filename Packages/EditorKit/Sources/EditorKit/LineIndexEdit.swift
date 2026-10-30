/// How an edit changed a document's lines: the old lines it touched and how many lines replace them.
///
/// This is exactly what `LineStateCache.replaceLines(in:with:)` takes.
struct LineIndexEdit: Sendable, Equatable {
    /// The lines (in the old document) whose text changed, including the line holding the edit's end.
    let oldLines: Range<Int>
    /// The number of lines that now stand where `oldLines` were.
    let newLineCount: Int

    /// Lines added (positive) or removed (negative) by the edit.
    var lineDelta: Int {
        newLineCount - oldLines.count
    }
}
