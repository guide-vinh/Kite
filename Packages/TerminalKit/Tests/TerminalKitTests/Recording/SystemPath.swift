import Darwin
import Foundation

/// The system default PATH (`confstr(_CS_PATH)`) and executable lookup on it, so most recordings depend on nothing
/// the developer installed. A script whose program is not part of the system (htop, fzf) looks it up on the
/// login-shell PATH instead (`ProgramLookup.loginShellPath`, `LoginShellPath`); directories are never named.
enum SystemPath {
    /// The system default PATH, or `nil` when `confstr` fails.
    static var value: String? {
        let length = confstr(_CS_PATH, nil, 0)
        guard length > 0 else {
            return nil
        }
        var buffer = [CChar](repeating: 0, count: length)
        guard confstr(_CS_PATH, &buffer, length) > 0 else {
            return nil
        }
        return String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    /// The executable called `name` in the first system-PATH directory that has it.
    static func executable(named name: String) -> URL? {
        executable(named: name, onPath: value ?? "")
    }

    /// The executable called `name` in the first directory of `path` (`:`-separated) that has it.
    static func executable(named name: String, onPath path: String) -> URL? {
        let directories = path.split(separator: ":").map {
            URL(filePath: String($0), directoryHint: .isDirectory)
        }
        return directories.lazy
            .map { $0.appending(path: name) }
            .first { FileManager.default.isExecutableFile(atPath: $0.path(percentEncoded: false)) }
    }

    static func hasExecutable(named name: String) -> Bool {
        executable(named: name) != nil
    }
}
