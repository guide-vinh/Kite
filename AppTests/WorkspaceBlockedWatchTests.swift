import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// NFR-PERF-09 (LC6): opening a project never holds the main thread longer than `Timing.projectOpenMainThreadBudget`,
/// even while the watcher's start blocks its thread for seconds (the harness copy hung in `FSEventStreamCreate`'s
/// kernel `open()` while macOS asked for access to Documents). Once the start returns, the tree loads, events arrive
/// and `start()` returns when the stream ends.
@MainActor
struct WorkspaceBlockedWatchTests {
    /// How long the probe hops to the main actor while the start is held back (shorter than `WatchStartGate`'s limit).
    private static let probeWindow: Duration = .seconds(1)
    /// Pause between two hops of the probe.
    private static let probeInterval: Duration = .milliseconds(10)

    private let root = URL(filePath: "/project", directoryHint: .isDirectory)

    /// The longest single hop onto the main actor, sampled from off it for `window`.
    private nonisolated static func longestMainActorHop(during window: Duration) async -> Duration {
        let clock = ContinuousClock()
        let end = clock.now + window
        var longest = Duration.zero
        while clock.now < end {
            let before = clock.now
            await MainActor.run {}
            longest = max(longest, clock.now - before)
            do {
                try await Task.sleep(for: probeInterval)
            } catch {
                return longest // Cancelled: report what was measured.
            }
        }
        return longest
    }

    @Test(.tags(.timingBudget), .runsTimingBudget)
    func aBlockedWatchStartNeverStallsTheMainThreadAndEventsArriveAfterIt() async {
        let gate = WatchStartGate()
        let fixture = WorkspaceFixture(watcher: FakeFileWatcher(startGate: gate))
        await fixture.lister.setChildren([FileNodeFactory.file("README.md", in: root)], of: root)
        let workspace = fixture.makeWorkspace(project: root)
        let probe = Task.detached { await Self.longestMainActorHop(during: Self.probeWindow) }
        let returned = OSAllocatedUnfairLock(initialState: false)
        let start = Task {
            await workspace.start()
            returned.withLock { $0 = true }
        }
        defer { start.cancel() }

        #expect(await Poll.until { gate.isBlocked }, "the watcher's start is held back")
        let stall = await probe.value
        #expect(gate.isBlocked, "still held back after the probe window")
        #expect(stall <= Timing.projectOpenMainThreadBudget, "longest main-thread stall \(stall)")

        gate.unblock()
        #expect(await Poll.until { workspace.tree.isRootLoaded })
        #expect(fixture.watcher.roots == [root])
        let listed = await fixture.lister.listCount(of: root)
        fixture.watcher.send(FileChangeEvent(directories: [root], gitMetadataChanged: false, requiresRescan: false))
        #expect(await Poll.until { await fixture.lister.listCount(of: root) > listed }, "an event lists the root again")

        fixture.watcher.finish()
        #expect(await Poll.until { returned.withLock { $0 } }, "start() returns once the stream ends")
    }
}

