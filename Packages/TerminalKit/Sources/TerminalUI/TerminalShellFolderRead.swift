import CoreKit
import Foundation

/// One read of a session's shell folder that answers within a timeout: the session's answer if it comes first, else
/// `nil` (the caller keeps the folder it knew). Both racers run on the main actor; only the session's own read leaves
/// it (libproc, off the main actor), so the main actor never waits.
@MainActor
public final class TerminalShellFolderRead {
    private var continuation: CheckedContinuation<URL?, Never>?
    private var racers: [Task<Void, Never>] = []

    private init() {}

    /// The shell folder of `session`, or `nil` when unreadable or slower than `timeout`.
    public static func folder(of session: any TerminalSession, timeout: Duration) async -> URL? {
        let read = TerminalShellFolderRead()
        return await withCheckedContinuation { continuation in
            read.continuation = continuation
            read.racers = [
                Task { @MainActor in
                    await read.finish(session.shellWorkingDirectory())
                },
                Task { @MainActor in
                    // Cancelled when the session answered first; then `finish` below is a no-op anyway.
                    try? await Task.sleep(for: timeout)
                    read.finish(nil)
                },
            ]
        }
    }

    /// The first answer wins; later ones are dropped.
    private func finish(_ folder: URL?) {
        guard let continuation else {
            return
        }
        self.continuation = nil
        continuation.resume(returning: folder)
        racers.forEach { $0.cancel() }
    }
}
