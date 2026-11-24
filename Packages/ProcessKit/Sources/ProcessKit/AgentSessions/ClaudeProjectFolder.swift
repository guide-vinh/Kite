/// Claude Code's project folder name for a working directory (step 52): every UTF-16 unit that is not an ASCII
/// letter or digit becomes `-` (Claude Code's `replace(/[^a-zA-Z0-9]/g, "-")`). Pure.
enum ClaudeProjectFolder {
    private static let replacement = "-"

    /// The encoded name, or `nil` when it is longer than `ProcessKitLimits.claudeProjectFolderNameMaxLength`: Claude
    /// Code shortens those with its own hash, so the reader searches instead of rebuilding the name.
    static func name(forWorkingDirectory path: String) -> String? {
        let encoded = path.utf16.map { unit in
            isASCIIAlphanumeric(unit) ? String(UnicodeScalar(UInt8(unit))) : replacement
        }.joined()
        return encoded.count > ProcessKitLimits.claudeProjectFolderNameMaxLength ? nil : encoded
    }

    /// A session id is used as a file name only when it is letters, digits and `-` (a uuid), so it cannot leave the
    /// projects folder.
    static func isSafeSessionID(_ id: String) -> Bool {
        !id.isEmpty && id.utf16.count <= ProcessKitLimits.agentSessionIDMaxLength
            && id.utf16.allSatisfy { isASCIIAlphanumeric($0) || $0 == hyphen }
    }

    private static let hyphen = UInt16(UInt8(ascii: "-"))

    private static func isASCIIAlphanumeric(_ unit: UInt16) -> Bool {
        switch unit {
        case UInt16(UInt8(ascii: "a")) ... UInt16(UInt8(ascii: "z")),
             UInt16(UInt8(ascii: "A")) ... UInt16(UInt8(ascii: "Z")),
             UInt16(UInt8(ascii: "0")) ... UInt16(UInt8(ascii: "9")):
            true
        default:
            false
        }
    }
}
