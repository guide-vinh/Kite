import CoreKit
import Foundation

/// Returns queued `FakeTerminalSession`s (or a fresh default one) and records every configuration it was asked for.
@MainActor
final class FakeTerminalSessionProvider: TerminalSessionProvider {
    /// Sessions handed out first, in order.
    var queued: [FakeTerminalSession] = []
    private(set) var configurations: [TerminalConfiguration] = []
    private(set) var sessions: [FakeTerminalSession] = []

    func makeSession(configuration: TerminalConfiguration) -> any TerminalSession {
        configurations.append(configuration)
        let session = queued.isEmpty ? FakeTerminalSession() : queued.removeFirst()
        session.configuration = configuration
        sessions.append(session)
        return session
    }
}
