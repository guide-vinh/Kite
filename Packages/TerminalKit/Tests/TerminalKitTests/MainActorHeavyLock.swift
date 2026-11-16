/// A first-come, first-served lock that suspends its waiters instead of blocking a thread (`MainActorHeavyTrait`):
/// a waiting test holds no thread and has no job on the main actor.
actor MainActorHeavyLock {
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
