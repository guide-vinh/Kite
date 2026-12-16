/// What a Claude Code session's own pid file says about Remote Control (RCRESUME2, FR-TERM-108): the PO turns it on
/// inside a running session (`/remote-control`), which its arguments never show. `sessions/<pid>.json` is Claude
/// Code's internal, undocumented format (ADR 2026-12-16 resume-keeps-remote-control-from-the-process-arguments,
/// addendum): a non-empty `bridgeSessionId` means Remote Control is on, `name` is the session's name.
public struct AgentSessionRemoteControl: Sendable, Equatable {
    /// Whether the file names a Remote Control bridge.
    public let isOn: Bool
    /// The session's name, when the file has a non-empty one.
    public let name: String?

    public init(isOn: Bool, name: String? = nil) {
        self.isOn = isOn
        self.name = name.flatMap { $0.isEmpty ? nil : $0 }
    }
}
