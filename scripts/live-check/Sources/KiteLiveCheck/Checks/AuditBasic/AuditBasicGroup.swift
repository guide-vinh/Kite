/// AUDITBASIC checks (`AB.*`): basic everyday features in `--mode background` (AX actions and the command channel).
@MainActor
enum AuditBasicGroup {
    static func checks() -> [any Check] {
        [
            AuditBasicEditorCheck(),
            AuditBasicDiskCheck(),
            AuditBasicGitCheck(),
            AuditBasicTerminalCheck(),
            AuditBasicCloseCheck(),
        ]
    }
}
