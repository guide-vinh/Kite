import Foundation

/// Reads Claude Code's config folder from a process's `KERN_PROCARGS2` buffer (CHATVIEW; ADR 2026-12-02
/// claude-config-folder-from-the-process-environment). Pure.
///
/// The buffer is: `argc` (an `Int32` in host byte order), the executable path and its NUL, NUL padding, `argc`
/// arguments each ended by a NUL, then the environment's `KEY=VALUE` strings each ended by a NUL, ended by an empty
/// string (the system's own strings may follow). Exactly one key is looked for, `CLAUDE_CONFIG_DIR`, and only in the
/// environment section: an argument that reads `CLAUDE_CONFIG_DIR=…` never matches. Nothing else is kept or returned.
enum ProcessArgumentsEnvironmentParser {
    private static let keyPrefix = Array((AgentConfigDirectories.claudeVariable + "=").utf8)
    private static let terminator: UInt8 = 0
    private static let absolutePathPrefix = "/"

    /// The absolute folder `CLAUDE_CONFIG_DIR` names, or `nil` when the key is absent, its value is empty, relative or
    /// not UTF-8, or the buffer is malformed or truncated.
    static func claudeConfigFolder(in buffer: [UInt8]) -> URL? {
        guard let start = environmentStart(in: buffer),
              let value = firstValue(in: buffer, from: start),
              value.hasPrefix(absolutePathPrefix)
        else {
            return nil
        }
        return URL(filePath: value, directoryHint: .isDirectory)
    }

    /// The index of the first environment string: past `argc`, the executable path, its padding and the arguments.
    private static func environmentStart(in buffer: [UInt8]) -> Int? {
        let countSize = MemoryLayout<Int32>.size
        guard buffer.count > countSize else {
            return nil
        }
        let argc = buffer.withUnsafeBytes { $0.loadUnaligned(as: Int32.self) }
        guard argc >= 0, Int(argc) < buffer.count, let pathEnd = stringEnd(in: buffer, from: countSize) else {
            return nil
        }
        var index = pathEnd + 1
        while index < buffer.count, buffer[index] == terminator {
            index += 1
        }
        for _ in 0 ..< argc {
            guard let end = stringEnd(in: buffer, from: index) else {
                return nil
            }
            index = end + 1
        }
        return index
    }

    /// The value of the first `CLAUDE_CONFIG_DIR=` string from `start` up to the empty string that ends the
    /// environment. A last string cut off by the buffer's end is not used.
    private static func firstValue(in buffer: [UInt8], from start: Int) -> String? {
        var index = start
        while let end = stringEnd(in: buffer, from: index), end > index {
            let entry = buffer[index ..< end]
            if entry.starts(with: keyPrefix) {
                return String(bytes: entry.dropFirst(keyPrefix.count), encoding: .utf8)
            }
            index = end + 1
        }
        return nil
    }

    /// The index of the NUL ending the string at `index`, or `nil` when the buffer ends first.
    private static func stringEnd(in buffer: [UInt8], from index: Int) -> Int? {
        guard index < buffer.count else {
            return nil
        }
        return buffer[index...].firstIndex(of: terminator)
    }
}
