import Foundation

/// Pure helpers for local `file` URIs (OSC 7 and `HyperlinkOpenPolicy`): the local-host rule, percent-decoding with
/// checks, and lexical path standardisation. Nothing here touches the file system.
enum LocalFilePath {
    static let separator: Character = "/"
    private static let root = "/"
    private static let currentDirectory = "."
    private static let parentDirectory = ".."
    private static let localhost = "localhost"

    /// True when `host` is empty, `localhost` or one of `localHostNames` (ASCII case-insensitive).
    static func isLocalHost(_ host: some StringProtocol, localHostNames: [String]) -> Bool {
        let host = host.lowercased()
        return host.isEmpty || host == localhost || localHostNames.contains { $0.lowercased() == host }
    }

    /// `percentEncoded` decoded: `nil` when a `%` escape is malformed, the bytes are not valid UTF-8, the path is not
    /// absolute or it holds a control character (C0, DEL, C1) after decoding.
    static func decodedPath(_ percentEncoded: some StringProtocol) -> String? {
        guard let path = String(percentEncoded).removingPercentEncoding, path.hasPrefix(root) else {
            return nil
        }
        let hasControl = path.unicodeScalars.contains { $0.properties.generalCategory == .control }
        return hasControl ? nil : path
    }

    /// `path` (absolute) with empty and `.` components removed and each `..` removing the component before it;
    /// `..` at the root stays at the root. No trailing `/` except for the root itself.
    static func standardized(_ path: String) -> String {
        var components: [Substring] = []
        for component in path.split(separator: separator) {
            switch component {
            case Substring(currentDirectory):
                continue
            case Substring(parentDirectory):
                _ = components.popLast()
            default:
                components.append(component)
            }
        }
        return root + components.joined(separator: String(separator))
    }

    /// True when standardized `path` is `root` or below it, compared by whole path components (`/a/bc` is not
    /// inside `/a/b`). Both must be absolute; `root` is standardized here.
    static func isInside(_ path: String, root projectRoot: String) -> Bool {
        guard projectRoot.hasPrefix(root) else {
            return false
        }
        let rootComponents = standardized(projectRoot).split(separator: separator)
        let pathComponents = path.split(separator: separator)
        return pathComponents.starts(with: rootComponents)
    }
}
