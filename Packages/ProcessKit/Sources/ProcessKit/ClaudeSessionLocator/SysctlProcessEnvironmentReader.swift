import CoreKit
import Foundation

/// Reads `CLAUDE_CONFIG_DIR` from a Claude Code process's `KERN_PROCARGS2` buffer (CHATVIEW; ADR 2026-12-02
/// claude-config-folder-from-the-process-environment): only a process of the current user that started when the
/// identity says (`ProcessArgumentsSysctl`). The buffer is handed to `ProcessArgumentsEnvironmentParser`, then wiped
/// and dropped; nothing else of it is kept. Failures answer `nil` and are logged by name and errno only, never with a
/// value.
struct SysctlProcessEnvironmentReader: ProcessEnvironmentReading {
    let log: any AgentSessionFactsLogging

    func claudeConfigFolder(of process: AgentProcessIdentity) -> URL? {
        let log = log
        let sysctl = ProcessArgumentsSysctl { failure, code in
            log.record(.processEnvironmentUnread(failure, errno: code))
        }
        return sysctl.read(process, parse: ProcessArgumentsEnvironmentParser.claudeConfigFolder(in:))
    }
}
