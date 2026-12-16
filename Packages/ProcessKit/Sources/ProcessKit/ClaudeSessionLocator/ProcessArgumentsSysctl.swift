import CoreKit
import Darwin
import Foundation

/// The `KERN_PROCARGS2` read the process readers share (CHATVIEW's `SysctlProcessEnvironmentReader`, RCRESUME's
/// `SysctlAgentLaunchOptionsReader`): only a process of the current user that started when the identity says. The
/// buffer is handed to `parse`, then wiped and dropped; nothing else of it is kept. Failures answer `nil` and are
/// passed to `failed` by name and errno only, never with a value.
struct ProcessArgumentsSysctl {
    let failed: (ProcessEnvironmentFailure, Int32) -> Void

    func read<Value>(_ process: AgentProcessIdentity, parse: ([UInt8]) -> Value?) -> Value? {
        guard let owner = Self.owner(of: process) else {
            failed(.noSuchProcess, errno)
            return nil
        }
        guard owner == getuid() else {
            failed(.otherUser, 0)
            return nil
        }
        guard let size = argumentsMaxBytes() else {
            return nil
        }
        var buffer = [UInt8](repeating: 0, count: size)
        defer {
            buffer.withUnsafeMutableBytes { bytes in
                _ = memset_s(bytes.baseAddress, bytes.count, 0, bytes.count)
            }
        }
        var length = size
        var name: [Int32] = [CTL_KERN, KERN_PROCARGS2, process.pid]
        guard sysctl(&name, u_int(name.count), &buffer, &length, nil, 0) == 0 else {
            failed(.sysctlFailed, errno)
            return nil
        }
        return parse(Array(buffer.prefix(min(length, size))))
    }

    /// The owner's uid of the process, when it runs and started within the tolerance of `process.startedAt` (a
    /// reused pid does not).
    private static func owner(of process: AgentProcessIdentity) -> uid_t? {
        let tolerance = ProcessKitTiming.agentStartTimeTolerance / .seconds(1)
        guard let info = ProcessBSDInfo(pid: process.pid),
              abs(info.startedAt.timeIntervalSince(process.startedAt)) <= tolerance
        else {
            return nil
        }
        return info.owner
    }

    /// `kern.argmax`, the largest arguments + environment buffer, when it is usable.
    private func argumentsMaxBytes() -> Int? {
        var value: Int32 = 0
        var length = MemoryLayout<Int32>.size
        var name: [Int32] = [CTL_KERN, KERN_ARGMAX]
        guard sysctl(&name, u_int(name.count), &value, &length, nil, 0) == 0 else {
            failed(.sysctlFailed, errno)
            return nil
        }
        guard value > 0, Int(value) <= ProcessKitLimits.processArgumentsMaxBytes else {
            failed(.bufferSize, 0)
            return nil
        }
        return Int(value)
    }
}
