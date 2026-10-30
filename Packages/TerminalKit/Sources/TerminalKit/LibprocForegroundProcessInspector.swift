import CoreKit
import Darwin

/// Reads a pty's foreground process group with `tcgetpgrp` and names its processes with libproc (no shell-outs).
///
/// The shell's own group (or no readable group, e.g. a descriptor that is not a terminal) is `.idle`. Another group is
/// `.running` with the names of its processes (`proc_pidpath` last component, else `proc_name`), unique and in pid
/// order. If the group's members cannot be listed, the group leader (pid = pgid) is named.
///
/// Known limitations:
/// - `exec program` in the shell replaces the shell in place (same pid and group), so it reads as idle.
/// - Background jobs (`cmd &`, or a job sent to the background with ⌃Z + `bg`) are not detected: only the foreground
///   group counts, and once the prompt is back that group is the shell's, so the session reads as idle and closing it
///   (which hangs up the shell, ending its jobs) asks no question. Documented in FR-TERM-06.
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
        return .running(processNames: Self.processNames(inGroup: group))
    }

    /// Names of the processes in `group`, unique, in pid order; empty when none could be read.
    static func processNames(inGroup group: pid_t) -> [String] {
        let members = processIDs(inGroup: group) ?? [group]
        var seen: Set<String> = []
        return members.sorted().compactMap(processName(of:)).filter { seen.insert($0).inserted }
    }

    /// The pids in `group`, or `nil` when the list could not be read (or is empty).
    private static func processIDs(inGroup group: pid_t) -> [pid_t]? {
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

    /// The executable's file name, else the kernel's short process name; `nil` when neither can be read.
    private static func processName(of pid: pid_t) -> String? {
        var path = [CChar](repeating: 0, count: ForegroundProcessLimits.pathBufferSize)
        let pathLength = proc_pidpath(pid, &path, UInt32(path.count))
        if pathLength > 0, let name = string(from: path).split(separator: pathSeparator).last {
            return String(name)
        }
        var shortName = [CChar](repeating: 0, count: ForegroundProcessLimits.nameBufferSize)
        guard proc_name(pid, &shortName, UInt32(shortName.count)) > 0 else {
            return nil
        }
        let name = string(from: shortName)
        return name.isEmpty ? nil : name
    }

    private static let pathSeparator: Character = "/"

    /// The NUL-terminated UTF-8 text in `buffer`.
    private static func string(from buffer: [CChar]) -> String {
        String(decoding: buffer.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
    }
}
