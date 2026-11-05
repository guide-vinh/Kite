/// Records whether an async call under test has returned, and the tree rows it left behind at that moment, so a test
/// can check "not returned yet" at a point it reached through fake signals, without waiting on the call.
@MainActor
final class ReturnProbe {
    private(set) var hasReturned = false
    private(set) var namesAtReturn: [String] = []

    func markReturned(names: [String]) {
        hasReturned = true
        namesAtReturn = names
    }
}
