/// The LC2 AI-session and secure-input checks (LC2 Peer 1). They drive the copy through `T43Driver`, `TerminalDriver`
/// and `V1Workspace`, run only the harness's stubs (`L2StubDriver`), and close their projects at the end. L2.ai.facts,
/// L2.ai.inactive, L2.hub.default and L2.hub.notice have no implementation on purpose: their catalog entries are NOT
/// RUN or needs-a-person with the reason.
@MainActor
enum L2AIGroup {
    static func checks() -> [any Check] {
        [
            L2StubCheck(),
            L2MenuBarIconCheck(),
            L2MenuBarRowsCheck(),
            L2MenuBarKeysCheck(),
            L2SecureInputCheck(),
            L2CodexPillCheck(),
        ]
    }
}
