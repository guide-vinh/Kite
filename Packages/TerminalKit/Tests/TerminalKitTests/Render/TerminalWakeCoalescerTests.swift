import AppKit
import os
@testable import TerminalKit
import Testing

/// At most one main-actor wake pending per view, however many feeds happen (T10 test 12, T8 note).
@MainActor
struct TerminalWakeCoalescerTests {
    private static let feedCount = 500

    /// Keeps the scheduled jobs instead of running them.
    private final class HeldJobs: Sendable {
        private let jobs = OSAllocatedUnfairLock<[@MainActor @Sendable () -> Void]>(initialState: [])

        var count: Int {
            jobs.withLock { $0.count }
        }

        var scheduler: TerminalWakeCoalescer.Scheduler {
            { [self] job in jobs.withLock { $0.append(job) } }
        }

        @MainActor func runAll() {
            let taken = jobs.withLock { jobs in
                defer { jobs = [] }
                return jobs
            }
            taken.forEach { $0() }
        }
    }

    @Test func manyRequestsScheduleOneWakeAndTheWakeClearsTheFlagFirst() {
        let held = HeldJobs()
        let coalescer = TerminalWakeCoalescer(schedule: held.scheduler)
        let wakes = Counter()
        for _ in 0 ..< Self.feedCount {
            coalescer.request { wakes.increment() }
        }
        #expect(held.count == 1)
        #expect(coalescer.isPending)

        held.runAll()
        #expect(wakes.value == 1)
        #expect(!coalescer.isPending)
        coalescer.request { wakes.increment() } // output after the wake started schedules the next one
        #expect(held.count == 1)
    }

    /// Feeds from other threads while the main actor is busy (this test holds it): exactly one wake task is
    /// scheduled, and it runs once when the main actor is free.
    @Test func feedsWhileTheMainActorIsBlockedScheduleExactlyOneWakeTask() async throws {
        let scheduled = OSAllocatedUnfairLock(initialState: 0)
        let counting: TerminalWakeCoalescer.Scheduler = { job in
            scheduled.withLock { $0 += 1 }
            TerminalWakeCoalescer.mainActorTask(job)
        }
        let engine = TerminalEngine(columns: 20, rows: 5)
        let view = try TerminalGridView(
            engine: engine, fontName: TerminalTestSupport.missingFontName, fontSize: RenderTestSupport.fontSize,
            colors: TerminalRenderColors(theme: KiteSkyTheme.theme(.light)), logger: TerminalTestSupport.logger,
            reduceMotion: { false }, workspaceNotifications: NotificationCenter(), wakeScheduler: counting
        )
        ScrollerStylePin.pin(view)
        let wakes = Counter()
        view.onWake = { wakes.increment() }
        // The main actor stays busy until the feeding threads finish: no wake can run in between.
        DispatchQueue.concurrentPerform(iterations: Self.feedCount) { index in
            engine.feed(Array("x\(index) ".utf8))
        }
        #expect(scheduled.withLock { $0 } == 1)

        #expect(try await TerminalTestSupport.waitUntil { wakes.value == 1 })
        try await Task.sleep(for: TerminalTestSupport.settleInterval)
        #expect(wakes.value == 1)
        #expect(scheduled.withLock { $0 } == 1)
    }
}
