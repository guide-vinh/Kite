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
    /// How long the heartbeat runs on the main actor while the start is held back.
    private static let probeWindow: Duration = .seconds(1)
    /// How long the start is held back at most: past the probe window, so the heartbeat overlaps the hold.
    private static let startHeldBack: Duration = .seconds(2)
    /// The heartbeat's sleep between two beats.
    private static let probeInterval: Duration = .milliseconds(10)

    private let root = URL(filePath: "/project", directoryHint: .isDirectory)

    /// A main-actor heartbeat for `window`: the longest time a beat came late (past its sleep), i.e. the longest
    /// stretch
    /// in which the main actor ran nothing else.
    private static func longestMainActorStall(during window: Duration) async -> Duration {
        let clock = ContinuousClock()
        let end = clock.now + window
        var last = clock.now
        var longest = Duration.zero
        while clock.now < end {
            do {
                try await Task.sleep(for: probeInterval)
            } catch {
                return longest // Cancelled: report what was measured.
            }
            let now = clock.now
            longest = max(longest, now - last - probeInterval)
            last = now
        }
        return longest
    }

    @Test(.tags(.timingBudget), .runsTimingBudget)
    func aBlockedWatchStartNeverStallsTheMainThreadAndEventsArriveAfterIt() async {
        let gate = WatchStartGate(limit: Self.startHeldBack)
        let fixture = WorkspaceFixture(watcher: FakeFileWatcher(startGate: gate))
        await fixture.lister.setChildren([FileNodeFactory.file("README.md", in: root)], of: root)
        let workspace = fixture.makeWorkspace(project: root)
        let probe = Task { await Self.longestMainActorStall(during: Self.probeWindow) }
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
