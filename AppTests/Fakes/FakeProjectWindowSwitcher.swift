import Foundation
@testable import Kite

/// Records the rail's window requests.
@MainActor
final class FakeProjectWindowSwitcher: ProjectWindowSwitching {
    struct Switch: Equatable {
        let target: URL
        let source: URL
    }

    private(set) var switches: [Switch] = []
    /// When each switch came, so a latency test measures to the switch itself, not to its own next turn (which
    /// other tests' main-actor work in a full `make test` can delay).
    private(set) var switchTimes: [ContinuousClock.Instant] = []
    private(set) var closeRequests: [URL] = []

    func bringForward(_ target: URL, matchingFrameOf source: URL) {
        switches.append(Switch(target: target, source: source))
        switchTimes.append(.now)
    }

    func requestClose(_ url: URL) {
        closeRequests.append(url)
    }
}
