import Foundation
@testable import Kite
import os

/// `HubDashboardFileReading` returning set sources and roots, counting reads.
final class FakeHubDashboardReader: HubDashboardFileReading {
    private let state: OSAllocatedUnfairLock<(sources: HubDashboardSources?, roots: [URL], reads: [URL])>

    init(sources: HubDashboardSources? = nil, roots: [URL] = []) {
        state = OSAllocatedUnfairLock(initialState: (sources, roots, []))
    }

    var reads: [URL] {
        state.withLock { $0.reads }
    }

    func set(_ sources: HubDashboardSources) {
        state.withLock { $0.sources = sources }
    }

    func read(hub: URL) async -> HubDashboardSources {
        state.withLock { current in
            current.reads.append(hub)
            return current.sources ?? HubDashboardSources(
                hub: hub, projects: .failure(HubFileFailure(problem: .missing)),
                ledger: .failure(HubFileFailure(problem: .missing)), statuses: [:],
                readAt: Date(timeIntervalSince1970: 0)
            )
        }
    }

    func watchRoots(for _: HubDashboardSources) async -> [URL] {
        state.withLock { $0.roots }
    }
}
