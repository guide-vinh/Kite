/// V1 checks (V1-stable Acceptance 1–4), run before A–Z. Each opens fixture projects, drives the copy through
/// `InputGate`, decides from AX values / `ps` / tool output, and closes what it opened (`V1Workspace`).
@MainActor
enum V1Group {
    static func checks() -> [any Check] {
        [
            V1SoakCheck(),
            V1ReplayCheck(),
            V1ClaudeCheck(),
            V1Switch8Check(),
            V1RestoreCheck(),
            V1PerfCheck(),
            V1UpdaterCheck(),
        ]
    }
}
