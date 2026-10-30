import Foundation
@testable import Kite

/// Records the URLs it was asked to open; returns `succeeds` (set `false` to simulate "no app could open it").
@MainActor
final class FakeDefaultAppOpener: DefaultAppOpening {
    private(set) var opened: [URL] = []
    var succeeds = true

    func open(_ url: URL) -> Bool {
        opened.append(url)
        return succeeds
    }
}
