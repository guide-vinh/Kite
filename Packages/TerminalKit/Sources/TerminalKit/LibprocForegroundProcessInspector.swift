import CoreKit
import Darwin
import TerminalCore

/// Reads a pty's foreground process group with `tcgetpgrp` and names its processes with libproc (no shell-outs).
///
/// The shell's own group (or no readable group, e.g. a descriptor that is not a terminal) is `.idle`. Another group is
/// `.running` with the names of its processes (`proc_pidpath` last component, else `proc_name`), unique and in pid
/// order. If the group's members cannot be listed, the group leader (pid = pgid) is named. `includesClaude` is set
/// when a member's resolved executable path (or, unreadable, its short name) names Claude Code by the agent rule
/// (`AgentExecutableRule`), and `includesCodex` when one names Codex by it; the path is read once per process and
/// never logged.
///
/// Known limitations:
/// - `exec program` in the shell replaces the shell in place (same pid and group), so it reads as idle.
/// - Background jobs (`cmd &`, or a job sent to the background with ⌃Z + `bg`) are not seen here: only the foreground
///   group counts, and once the prompt is back that group is the shell's. `shellJobs(shellPID:)` reads them (the
///   shell's children), for the question before closing (FIXBASICS, FR-TERM-06).
public struct LibprocForegroundProcessInspector: ForegroundProcessInspecting {
    public init() {}

    /// `@concurrent`: the system calls always run on the global concurrent executor, never on the caller's actor.
    @concurrent
    public func activity(shellPID: Int32, terminalDescriptor: Int32) async -> TerminalForegroundActivity {
        defer {
            if terminalDescriptor >= 0 {
                close(terminalDescriptor)
            }
        }
        guard terminalDescriptor >= 0 else {
            return .idle
        }
        let group = tcgetpgrp(terminalDescriptor)
        guard group > 0, group != shellPID else {
            return .idle
        }
        let processes = Self.processes(inGroup: group)
        return .running(
            processNames: processes.names, includesClaude: processes.includesClaude,
            includesCodex: processes.includesCodex
        )
    }

    /// Names of the processes in `group`, unique, in pid order (empty when none could be read), and whether one of
    /// them is the Claude Code CLI or the Codex CLI (`AgentExecutableRule`).
    static func processes(inGroup group: pid_t) -> (names: [String], includesClaude: Bool, includesCodex: Bool) {
        processes(processIDs(inGroup: group) ?? [group])
    }

    /// Names of the processes `members`, unique, in pid order, and whether one of them is an agent CLI.
    static func processes(_ members: [pid_t]) -> (names: [String], includesClaude: Bool, includesCodex: Bool) {
        var seen: Set<String> = []
        var names: [String] = []
        var includesClaude = false
        var includesCodex = false
        for executable in members.sorted().compactMap(executable(of:)) {
            let agents = AgentExecutableRule.agents(executablePath: executable.path)
            includesClaude = includesClaude || agents.contains(.claude)
            includesCodex = includesCodex || agents.contains(.codex)
            let name = displayName(executable.name)
            if !name.isEmpty, seen.insert(name).inserted {
                names.append(name)
            }
        }
        return (names, includesClaude, includesCodex)
    }

    /// `name` as the quit dialog may show it (SEC-11): controls and bidi controls removed (a file name may hold any
    /// of them), at most `ForegroundProcessLimits.maxDisplayNameLength` characters.
    static func displayName(_ name: String) -> String {
        String(OSCTitleSanitizer.removingControls(name).prefix(ForegroundProcessLimits.maxDisplayNameLength))
    }

    /// The pids in `group`, or `nil` when the list could not be read (or is empty).
    static func processIDs(inGroup group: pid_t) -> [pid_t]? {
        let byteCount = proc_listpids(UInt32(PROC_PGRP_ONLY), UInt32(group), nil, 0)
        guard byteCount > 0 else {
            return nil
        }
        let stride = MemoryLayout<pid_t>.stride
        let capacity = Int(byteCount) / stride + ForegroundProcessLimits.extraProcessSlots
        var pids = [pid_t](repeating: 0, count: capacity)
        let filled = pids.withUnsafeMutableBytes { buffer in
            proc_listpids(UInt32(PROC_PGRP_ONLY), UInt32(group), buffer.baseAddress, Int32(buffer.count))
        }
        guard filled > 0 else {
            return nil
        }
        let members = pids.prefix(Int(filled) / stride).filter { $0 > 0 }
        return members.isEmpty ? nil : Array(members)
    }

    /// The executable's resolved path and file name, else the kernel's short process name as both; `nil` when
    /// neither can be read.
    static func executable(of pid: pid_t) -> (name: String, path: String)? {
        var pathBuffer = [CChar](repeating: 0, count: ForegroundProcessLimits.pathBufferSize)
        let pathLength = proc_pidpath(pid, &pathBuffer, UInt32(pathBuffer.count))
        let path = string(from: pathBuffer)
        if pathLength > 0, let name = path.split(separator: pathSeparator).last {
            return (String(name), path)
        }
        var shortName = [CChar](repeating: 0, count: ForegroundProcessLimits.nameBufferSize)
        guard proc_name(pid, &shortName, UInt32(shortName.count)) > 0 else {
            return nil
        }
        let name = string(from: shortName)
        return name.isEmpty ? nil : (name, name)
    }

    private static let pathSeparator: Character = "/"

    /// The NUL-terminated UTF-8 text in `buffer`.
    private static func string(from buffer: [CChar]) -> String {
        String(decoding: buffer.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
    }
}
