import CoreKit
import Foundation

/// `ExternalURLOpening` that records the URLs it was asked to open and opens nothing.
@MainActor
final class FakeExternalURLOpener: ExternalURLOpening {
    private(set) var opened: [URL] = []

    nonisolated init() {}

    @discardableResult
    func open(_ url: URL) -> Bool {
        opened.append(url)
        return true
    }
}
