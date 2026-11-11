import Foundation

/// Only fixture paths reach the copy: `--open` of `explore` takes a path relative to the fixtures folder (no absolute
/// path, no `~`, no `..`), and every URL handed to the copy must lie strictly inside `AgentPaths.fixtures`.
public enum FixturePathPolicy {
    /// The cleaned relative path (no trailing `/`), or `UsageError.badOpenPath`.
    public static func relativePath(_ text: String) throws -> String {
        let trimmed = text.hasSuffix("/") ? String(text.dropLast()) : text
        let components = trimmed.split(separator: "/", omittingEmptySubsequences: false)
        guard !trimmed.isEmpty, !trimmed.hasPrefix("/"), !trimmed.hasPrefix("~"),
              !components.contains(where: { $0.isEmpty || $0 == ".." || $0 == "." })
        else { throw UsageError.badOpenPath(text) }
        return trimmed
    }

    /// `true` only for a strict descendant of the fixtures folder (after resolving `.` and `..`).
    public static func isFixture(_ url: URL, paths: AgentPaths) -> Bool {
        let base = paths.fixtures.standardizedFileURL.pathComponents
        let candidate = url.standardizedFileURL.pathComponents
        return url.isFileURL && candidate.count > base.count && Array(candidate.prefix(base.count)) == base
    }
}
