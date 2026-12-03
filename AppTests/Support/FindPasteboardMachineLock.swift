import Darwin
import Foundation

/// The find pasteboard is one for the whole machine, not one per process: a second Kite test run (another worktree's
/// `make test` or gate in the other heavy slot) types its own string into it, and a find bar that searches again
/// then searches for that string (measured in EditorKit's find tests: they fail on every run while another process
/// writes the find pasteboard). This `flock` on a file in the user's temporary folder keeps the find tests of every
/// Kite test process apart; the system drops it when the holding process ends, however it ends. Twin of
/// `Packages/EditorKit/Tests/EditorKitTests/FindPasteboardMachineLock.swift` (same file name, so the app's find tests
/// and EditorKit's keep apart too); `DiffHostedWindow.keepingFindPasteboard` takes it.
enum FindPasteboardMachineLock {
    static let fileName = "kite-tests-find-pasteboard.lock"
    /// Between two tries while another process holds it.
    static let retryInterval: Duration = .milliseconds(20)
    /// A holder is one find test (seconds); longer means it hangs, and the waiting test fails instead of hanging too.
    static let timeout: Duration = .seconds(180)

    struct TimedOut: Error, CustomStringConvertible {
        var description: String {
            "another Kite test process held the find pasteboard lock for \(FindPasteboardMachineLock.timeout)"
        }
    }

    struct Unavailable: Error, CustomStringConvertible {
        let code: Int32

        var description: String {
            "the find pasteboard lock file could not be opened (errno \(code))"
        }
    }

    /// The lock's descriptor once held; pass it to `release`.
    static func acquire() async throws -> Int32 {
        let descriptor = open(path(), O_CREAT | O_RDWR | O_CLOEXEC, S_IRUSR | S_IWUSR)
        guard descriptor >= 0 else {
            throw Unavailable(code: errno)
        }
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        while flock(descriptor, LOCK_EX | LOCK_NB) != 0 {
            guard clock.now < deadline else {
                close(descriptor)
                throw TimedOut()
            }
            do {
                try await Task.sleep(for: retryInterval)
            } catch {
                close(descriptor)
                throw error
            }
        }
        return descriptor
    }

    static func release(_ descriptor: Int32) {
        flock(descriptor, LOCK_UN)
        close(descriptor)
    }

    /// In the user's own temporary folder as the system names it (`confstr`), the same for `swift test` and the app's
    /// test host whatever `TMPDIR` each was given.
    private static func path() -> String {
        var buffer = [CChar](repeating: 0, count: Int(PATH_MAX))
        let length = confstr(_CS_DARWIN_USER_TEMP_DIR, &buffer, buffer.count)
        let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        let folder = length > 0 ? String(decoding: bytes, as: UTF8.self) : NSTemporaryDirectory()
        return URL(filePath: folder, directoryHint: .isDirectory).appending(path: fileName).path(percentEncoded: false)
    }
}
