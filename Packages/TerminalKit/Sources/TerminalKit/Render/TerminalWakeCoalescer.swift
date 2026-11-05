import os

/// At most one main-actor wake pending per view, however many feeds happen (T8 follow-up, ADR 0031 D6).
///
/// `request` runs on the feeding thread: the first request sets the "scheduled" flag and schedules one main-actor
/// job; later requests see the flag and do nothing. The job clears the flag **before** it runs the wake, so output
/// that arrives while the wake runs schedules the next one and is never missed.
final class TerminalWakeCoalescer: Sendable {
    /// Runs a main-actor job later. A seam: tests count or hold the jobs.
    typealias Scheduler = @Sendable (@escaping @MainActor @Sendable () -> Void) -> Void

    /// One `Task` on the main actor per scheduled wake.
    static let mainActorTask: Scheduler = { job in
        Task { @MainActor in job() }
    }

    private let scheduled = OSAllocatedUnfairLock(initialState: false)
    private let schedule: Scheduler

    init(schedule: @escaping Scheduler = mainActorTask) {
        self.schedule = schedule
    }

    /// True while a wake is scheduled and has not started yet.
    var isPending: Bool {
        scheduled.withLock { $0 }
    }

    /// Schedules `wake` on the main actor unless a wake is already pending. Callable from any thread.
    func request(_ wake: @escaping @MainActor @Sendable () -> Void) {
        let isFirst = scheduled.withLock { scheduled in
            defer { scheduled = true }
            return !scheduled
        }
        guard isFirst else {
            return
        }
        schedule { [self] in
            scheduled.withLock { $0 = false }
            wake()
        }
    }
}
