import Foundation
@testable import TerminalKit

/// A `TerminalWorkspace` that records what the production link handler would open or reveal (brief T12 B test 2);
/// it never calls `NSWorkspace`.
@MainActor
final class FakeWorkspace: TerminalWorkspace {
    private(set) var opened: [URL] = []
    private(set) var revealed: [[URL]] = []

    func open(_ url: URL) -> Bool {
        opened.append(url)
        return true
    }

    func activateFileViewerSelecting(_ fileURLs: [URL]) {
        revealed.append(fileURLs)
    }
}
