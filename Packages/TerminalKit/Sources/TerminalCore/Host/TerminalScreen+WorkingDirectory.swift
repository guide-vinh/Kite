import Foundation

/// OSC 7 working directory (TE-SEQ-30, TE-SEC-09): `OSC 7 ; file://<host>/<path> ST`.
///
/// Accepted only when the payload is valid UTF-8, the scheme is `file` (any case) followed by `//`, the host is
/// empty, `localhost` or one of `configuration.localHostNames` (any case), and the path (up to a `?` or `#`) is
/// absolute after percent-decoding, valid UTF-8, free of C0, DEL and C1, and at most
/// `TerminalLimits.maxWorkingDirectoryBytes`. Anything else is ignored (counted). The path is stored as a string
/// only; TerminalCore never opens it.
extension TerminalScreen {
    private static let fileSchemePrefix = "file://"
    private static let pathEnd: Set<Character> = ["?", "#"]

    /// The working directory, or `nil` when no program reported one.
    public var workingDirectory: String? {
        host.workingDirectory
    }

    mutating func setWorkingDirectory(_ argument: ArraySlice<UInt8>) -> SequenceOutcome {
        guard let path = Self.workingDirectoryPath(argument, localHostNames: host.configuration.localHostNames) else {
            return .ignored
        }
        host.setWorkingDirectory(path)
        return .handled
    }

    /// The checked path of an OSC 7 URI, or `nil` when the URI is not accepted.
    static func workingDirectoryPath(_ argument: ArraySlice<UInt8>, localHostNames: [String]) -> String? {
        guard let text = String(bytes: argument, encoding: .utf8),
              text.prefix(fileSchemePrefix.count).lowercased() == fileSchemePrefix
        else {
            return nil
        }
        let authorityAndPath = text.dropFirst(fileSchemePrefix.count)
        guard let pathStart = authorityAndPath.firstIndex(of: LocalFilePath.separator),
              LocalFilePath.isLocalHost(authorityAndPath[..<pathStart], localHostNames: localHostNames)
        else {
            return nil
        }
        let encodedPath = authorityAndPath[pathStart...].prefix { !pathEnd.contains($0) }
        guard let path = LocalFilePath.decodedPath(encodedPath),
              path.utf8.count <= TerminalLimits.maxWorkingDirectoryBytes
        else {
            return nil
        }
        return path
    }
}
