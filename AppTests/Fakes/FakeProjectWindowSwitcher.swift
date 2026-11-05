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
    private(set) var closeRequests: [URL] = []

    func bringForward(_ target: URL, matchingFrameOf source: URL) {
        switches.append(Switch(target: target, source: source))
    }

    func requestClose(_ url: URL) {
        closeRequests.append(url)
    }
}
