/// A fixed number of slots for child processes, handed out in arrival order. Waiting for a slot honours nothing but a
/// release: every process holding one has a timeout, so a slot always comes back.
actor ProcessSlots {
    private let limit: Int
    private var inUse = 0
    private var waiters: [CheckedContinuation<Void, Never>] = []

    init(limit: Int) {
        self.limit = max(limit, 1)
    }

    func acquire() async {
        guard inUse >= limit else {
            inUse += 1
            return
        }
        // The releasing caller hands its slot straight over, so `inUse` stays as it is.
        await withCheckedContinuation { waiters.append($0) }
    }

    func release() {
        guard !waiters.isEmpty else {
            inUse -= 1
            return
        }
        waiters.removeFirst().resume()
    }
}
