import Foundation

/// Where the editor area's divider was for one project (SPLIT, `AppSettings.editorPaneFractions`): the primary pane's
/// share of the area's width, kept while unsplit too so the next split opens there.
struct EditorPaneFractionRecord: Codable, Sendable, Equatable {
    /// The project folder (the key of the record).
    let project: URL
    let fraction: Double

    /// `records` with `record` stored for its project: moved to the front, other projects kept, the oldest dropped
    /// beyond `limit`.
    static func storing(_ record: Self, in records: [Self], limit: Int) -> [Self] {
        let others = records.filter { $0.project.standardizedFileURL != record.project.standardizedFileURL }
        return Array(([record] + others).prefix(limit))
    }

    /// The fraction stored for `project`, if any.
    static func fraction(for project: URL, in records: [Self]) -> Double? {
        records.first { $0.project.standardizedFileURL == project.standardizedFileURL }?.fraction
    }
}
