/// Creates terminal sessions. Implemented in TerminalKit and injected by the composition root.
@MainActor
public protocol TerminalSessionProvider {
    /// Returns a session that has not been started yet; call `start()` on it.
    func makeSession(configuration: TerminalConfiguration) -> any TerminalSession
}
