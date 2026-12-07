/// Reads the AI tools' account usage from local files, off the main actor: no network, no credentials. Implemented in
/// ProcessKit.
public protocol AccountUsageReading: Sendable {
    /// The newest reported usage per tool; a tool that reported nothing is absent.
    func usage() async -> [AgentToolKind: AccountUsage]
}
