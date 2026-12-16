import CoreKit
import Foundation
import os

/// Reads a Claude Code process's `--remote-control [name]` and `--add-dir` folders from its own arguments
/// (RCRESUME, FR-TERM-108; ADR 2026-12-16 resume-keeps-remote-control-from-the-process-arguments), off the main actor:
/// the `KERN_PROCARGS2` buffer (`ProcessArgumentsSysctl`, current user and start time checked) goes to
/// `ProcessArgumentsParser`, then `ClaudeLaunchArguments`; the buffer is wiped and nothing else of it is kept (no
/// prompt, no other option, no environment). Failures answer `nil` and are logged by name and errno only. RCRESUME2:
/// `sessionRemoteControl` asks the Claude session locator for what the process's pid file says.
public struct SysctlAgentLaunchOptionsReader: AgentLaunchOptionsReading {
    let log: any AgentSessionFactsLogging
    /// RCRESUME2: finds the process's `sessions/<pid>.json`, the source of Remote Control turned on inside a session.
    let sessionFiles: (any ClaudeSessionLocating)?

    public init(logger: Logger, sessionFiles: (any ClaudeSessionLocating)? = nil) {
        log = OSLogAgentSessionFactsLog(logger: logger)
        self.sessionFiles = sessionFiles
    }

    init(log: any AgentSessionFactsLogging, sessionFiles: (any ClaudeSessionLocating)? = nil) {
        self.log = log
        self.sessionFiles = sessionFiles
    }

    public func sessionRemoteControl(of process: AgentProcessIdentity) async -> AgentSessionRemoteControl? {
        await sessionFiles?.sessionRemoteControl(of: process)
    }

    public func launchOptions(of process: AgentProcessIdentity, workingDirectory: URL?) async -> AgentLaunchOptions? {
        guard process.kind == .claude else {
            return nil
        }
        let log = log
        let sysctl = ProcessArgumentsSysctl { failure, code in
            log.record(.processArgumentsUnread(failure, errno: code))
        }
        guard let arguments = sysctl.read(process, parse: ProcessArgumentsParser.arguments(in:)) else {
            return nil
        }
        return ClaudeLaunchArguments.options(in: arguments, workingDirectory: workingDirectory)
    }
}
