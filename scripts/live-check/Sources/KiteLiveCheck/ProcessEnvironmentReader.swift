import Darwin
import Foundation

/// The environment a process of this user was started with (`KERN_PROCARGS2`, as `ps -E` reads it), read-only.
/// AR.sparkle: proves that a Launch Services launch of the copy gets the fixture shell from `LSEnvironment`.
enum ProcessEnvironmentReader {
    /// `name`'s value in `pid`'s start environment; nil when absent or unreadable.
    static func value(_ name: String, pid: pid_t) -> String? {
        environment(pid: pid)?.first { $0.hasPrefix(name + "=") }.map { String($0.dropFirst(name.count + 1)) }
    }

    /// Every `NAME=value` entry of `pid`'s start environment, or nil when it cannot be read.
    static func environment(pid: pid_t) -> [String]? {
        var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid]
        var size = 0
        guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > MemoryLayout<Int32>.size else { return nil }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 3, &buffer, &size, nil, 0) == 0 else { return nil }
        let argc = buffer.withUnsafeBytes { $0.load(as: Int32.self) }
        let strings = buffer[MemoryLayout<Int32>.size ..< size].split(separator: 0, omittingEmptySubsequences: true)
            .map { String(decoding: $0, as: UTF8.self) }
        // The executable path, then argc arguments, then the environment.
        let skip = 1 + Int(argc)
        return strings.count > skip ? Array(strings[skip...]) : []
    }
}
