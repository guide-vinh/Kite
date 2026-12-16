import Foundation

/// Reads a process's arguments from its `KERN_PROCARGS2` buffer (RCRESUME). Pure (`ProcessArgumentsParserTests`).
///
/// The buffer is: `argc` (an `Int32` in host byte order), the executable path and its NUL, NUL padding, then `argc`
/// arguments each ended by a NUL (the environment follows and is never read here). The arguments go to
/// `ClaudeLaunchArguments`, which keeps only Remote Control and the `--add-dir` folders.
enum ProcessArgumentsParser {
    private static let terminator: UInt8 = 0

    /// `argv` (the program first), or `nil` when the buffer is malformed or truncated, or an argument is not UTF-8.
    static func arguments(in buffer: [UInt8]) -> [String]? {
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
        var arguments: [String] = []
        for _ in 0 ..< argc {
            guard let end = stringEnd(in: buffer, from: index),
                  let argument = String(bytes: buffer[index ..< end], encoding: .utf8)
            else {
                return nil
            }
            arguments.append(argument)
            index = end + 1
        }
        return arguments
    }

    /// The index of the NUL ending the string at `index`, or `nil` when the buffer ends first.
    private static func stringEnd(in buffer: [UInt8], from index: Int) -> Int? {
        guard index < buffer.count else {
            return nil
        }
        return buffer[index...].firstIndex(of: terminator)
    }
}
