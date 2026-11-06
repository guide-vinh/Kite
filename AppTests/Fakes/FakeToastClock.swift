/// The commit toast's `sleep`: records what was asked and waits until `fire()`.
actor FakeToastClock {
    private(set) var requests: [Duration] = []
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func sleep(_ duration: Duration) async {
        requests.append(duration)
        await withCheckedContinuation { waiters.append($0) }
    }

    func fire() {
        waiters.forEach { $0.resume() }
        waiters = []
    }
}
