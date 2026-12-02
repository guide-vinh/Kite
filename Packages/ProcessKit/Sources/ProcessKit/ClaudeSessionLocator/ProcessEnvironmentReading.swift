import CoreKit
import Foundation

/// Reads Claude Code's config folder from a running process's own environment (a seam: tests inject the value;
/// `SysctlProcessEnvironmentReader` in the app). Only `CLAUDE_CONFIG_DIR` is ever read.
protocol ProcessEnvironmentReading: Sendable {
    /// The absolute folder the process's `CLAUDE_CONFIG_DIR` names, or `nil` (not set, relative, or not readable).
    func claudeConfigFolder(of process: AgentProcessIdentity) -> URL?
}
