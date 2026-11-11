/// A first-come, first-served lock that suspends its waiters instead of blocking a thread, so tests on the main actor
/// can wait for it without stalling the main thread the holder needs.
actor FindPasteboardLock {
    private var isHeld = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func acquire() async {
        guard isHeld else {
            isHeld = true
            return
        }
        await withCheckedContinuation { waiters.append($0) }
    }

    /// Hands the lock to the longest waiter, which then holds it, or frees it.
    func release() {
        guard !waiters.isEmpty else {
            isHeld = false
            return
        }
        waiters.removeFirst().resume()
    }
}
