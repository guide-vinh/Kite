import CoreKit

/// Hands out queued `SurfaceFakeSession`s (or a fresh one) and records every configuration.
@MainActor
final class SurfaceFakeProvider: TerminalSessionProvider {
    var queued: [SurfaceFakeSession] = []
    private(set) var sessions: [SurfaceFakeSession] = []
    private(set) var configurations: [TerminalConfiguration] = []

    func makeSession(configuration: TerminalConfiguration) -> any TerminalSession {
        configurations.append(configuration)
        let session = queued.isEmpty ? SurfaceFakeSession() : queued.removeFirst()
        session.configuration = configuration
        sessions.append(session)
        return session
    }
}
