import Foundation
@testable import Kite

/// Records the URLs it was asked to reveal in Finder.
@MainActor
final class FakeFileRevealer: FileRevealing {
    private(set) var revealed: [URL] = []

    func reveal(_ url: URL) {
        revealed.append(url)
    }
}
