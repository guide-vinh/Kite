import CoreKit
import Foundation
@testable import Kite

/// A scripted `AIToolLocating`: returns `result` (or the answer set for a name in `results`), records the names it was
/// asked about, and can hold its answer until the test releases it.
final class FakeAIToolLocator: AIToolLocating, @unchecked Sendable {
    private let lock = NSLock()
    private var scripted: AIToolAvailability = .found
    private var scriptedByName: [String: AIToolAvailability] = [:]
    private var names: [String] = []
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var isHeld = false

    var result: AIToolAvailability {
        get { lock.withLock { scripted } }
        set { lock.withLock { scripted = newValue } }
    }

    /// Answers per tool name; a name not listed gets `result`.
    var results: [String: AIToolAvailability] {
        get { lock.withLock { scriptedByName } }
        set { lock.withLock { scriptedByName = newValue } }
    }

    var checkedNames: [String] {
        lock.withLock { names }
    }

    /// From now until `release()`, every check waits.
    func hold() {
        lock.withLock { isHeld = true }
    }

    func release() {
        let released: [CheckedContinuation<Void, Never>] = lock.withLock {
            isHeld = false
            defer { waiters = [] }
            return waiters
        }
        released.forEach { $0.resume() }
    }

    /// Answers the oldest waiting check only; the others keep waiting.
    func releaseFirst() {
        let first: CheckedContinuation<Void, Never>? = lock.withLock {
            waiters.isEmpty ? nil : waiters.removeFirst()
        }
        first?.resume()
    }

    func availability(of toolName: String, in _: ShellEnvironment) async -> AIToolAvailability {
        lock.withLock { names.append(toolName) }
        await withCheckedContinuation { continuation in
            let resumesNow: Bool = lock.withLock {
                guard isHeld else {
                    return true
                }
                waiters.append(continuation)
                return false
            }
            if resumesNow {
                continuation.resume()
            }
        }
        return results[toolName] ?? result
    }
}
