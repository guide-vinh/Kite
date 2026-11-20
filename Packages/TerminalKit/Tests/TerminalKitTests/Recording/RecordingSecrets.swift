import Darwin
import Foundation

/// Builds, at record time, the list of strings a recording must not contain.
enum RecordingSecrets {
    /// Environment keys whose values are fixed by the recorder or the scripts (not taken from the developer's
    /// machine), so they are not secrets. Every other value of the child environment (e.g. `HOME`) is one.
    static let allowedEnvironmentKeys: Set<String> = [
        "PATH",
        "TERM",
        "LANG",
        "GIT_CONFIG_NOSYSTEM",
        "GIT_AUTHOR_NAME",
        "GIT_AUTHOR_EMAIL",
        "GIT_AUTHOR_DATE",
        "GIT_COMMITTER_NAME",
        "GIT_COMMITTER_EMAIL",
        "GIT_COMMITTER_DATE",
        "FZF_DEFAULT_COMMAND",
    ]

    /// The temp `HOME`/working directory (as given and its `realpath`), the developer's home directory, user name,
    /// full name and each of its words, the host name (full and short), and every non-allowlisted environment value.
    /// Each path is listed with and without a trailing slash. `program`, a program found on the login-shell PATH, adds
    /// its path and its directory: they say where the recording machine installs things.
    static func collect(directory: URL, environment: [String: String], program: URL? = nil) -> [String] {
        let fullName = NSFullUserName()
        var secrets = [NSUserName(), fullName, ProcessInfo.processInfo.hostName]
        secrets += fullName.split(separator: " ").map(String.init)
        secrets += [shortHostName()].compactMap(\.self)
        let given = directory.path(percentEncoded: false)
        var paths = [given, realPath(given), NSHomeDirectory()].compactMap(\.self)
        if let program {
            paths += [
                program.path(percentEncoded: false),
                program.deletingLastPathComponent().path(percentEncoded: false),
            ]
        }
        secrets += paths.flatMap(withAndWithoutTrailingSlash)
        secrets += environment.filter { !allowedEnvironmentKeys.contains($0.key) }.map(\.value)
        return secrets
    }

    private static func withAndWithoutTrailingSlash(_ path: String) -> [String] {
        path.hasSuffix("/") && path.count > 1 ? [path, String(path.dropLast())] : [path, path + "/"]
    }

    private static func realPath(_ path: String) -> String? {
        guard let pointer = realpath(path, nil) else {
            return nil
        }
        defer { free(pointer) }
        return String(cString: pointer)
    }

    /// The `gethostname` name up to its first dot.
    static func shortHostName() -> String? {
        var buffer = [CChar](repeating: 0, count: Int(MAXHOSTNAMELEN) + 1)
        guard gethostname(&buffer, buffer.count - 1) == 0 else {
            return nil
        }
        let name = String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
        return name.split(separator: ".").first.map(String.init)
    }
}
