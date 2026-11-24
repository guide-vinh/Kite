import Foundation

/// Counts `ProjectWindowContent` body evaluations per project (`\.projectContentRenderLog`; `nil` in the app). Tests
/// use it to show that a project kept alive but hidden is not re-rendered by the shown project's changes (UX1-01).
@MainActor
final class ProjectContentRenderLog {
    private(set) var counts: [URL: Int] = [:]

    func record(_ url: URL) {
        counts[url, default: 0] += 1
    }

    func reset() {
        counts = [:]
    }

    func count(_ url: URL) -> Int {
        counts[url] ?? 0
    }
}
