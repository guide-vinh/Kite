import CoreKit
import Foundation

/// `IgnoreChecking` that reports a preset set of URLs as ignored and whose calls can be held one by one. While gating
/// is on, every call is announced to `nextStarted()` (after its gate exists) and waits until the test releases
/// exactly that call.
actor GatedIgnoreChecker: IgnoreChecking {
    struct Call: Equatable {
        let id: Int
        let paths: [URL]
    }

    /// Gated calls not yet taken by `nextStarted()`, in arrival order.
    private var unclaimed: [Call] = []
    private var claimers: [CheckedContinuation<Call, Never>] = []
    private let ignored: Set<URL>
    private var isGating = false
    private var gates: [Int: CheckedContinuation<Void, Never>] = [:]
    private var nextID = 0

    init(ignored: Set<URL> = []) {
        self.ignored = ignored
    }

    /// The next gated call to start (each call is returned once), waiting until one starts.
    func nextStarted() async -> Call {
        if !unclaimed.isEmpty {
            return unclaimed.removeFirst()
        }
        return await withCheckedContinuation { claimers.append($0) }
    }

    private func announce(_ call: Call) {
        if claimers.isEmpty {
            unclaimed.append(call)
        } else {
            claimers.removeFirst().resume(returning: call)
        }
    }

    /// Calls from now on wait until `release(_:)` names them.
    func startGating() {
        isGating = true
    }

    func release(_ call: Call) {
        gates.removeValue(forKey: call.id)?.resume()
    }

    func ignoredPaths(_ paths: [URL], repositoryRoot _: URL) async throws(GitError) -> Set<URL> {
        if isGating {
            let call = Call(id: nextID, paths: paths)
            nextID += 1
            await withCheckedContinuation { continuation in
                gates[call.id] = continuation
                announce(call)
            }
        }
        return ignored.intersection(paths)
    }
}
