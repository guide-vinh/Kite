/// `DebounceClock` on the real continuous clock (keeps counting while the Mac sleeps).
struct ContinuousDebounceClock: DebounceClock {
    var now: ContinuousClock.Instant {
        ContinuousClock.now
    }

    func sleep(until deadline: ContinuousClock.Instant) async throws {
        try await Task.sleep(until: deadline, clock: .continuous)
    }
}
