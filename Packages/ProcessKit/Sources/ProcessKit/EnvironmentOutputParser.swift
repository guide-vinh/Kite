import Foundation

/// Parses `env -0` output that follows a marker printed by the same command.
///
/// Only NUL-terminated entries are accepted; a trailing unterminated fragment is dropped.
/// Each entry is split at the first `=`; entries without `=`, with an empty name or with
/// invalid UTF-8 are skipped. Duplicate names: last wins.
public struct EnvironmentOutputParser: Sendable {
    public enum Failure: Error, Equatable {
        /// The marker does not occur in the output.
        case markerMissing
        /// The marker occurs but no valid entry follows it.
        case noEntries
    }

    private static let entryTerminator: UInt8 = 0
    private static let nameValueSeparator: Character = "="

    private let marker: Data

    public init(marker: String) {
        self.marker = Data(marker.utf8)
    }

    public func parse(_ output: Data) throws(Failure) -> [String: String] {
        guard !marker.isEmpty, let markerRange = output.range(of: marker) else { throw .markerMissing }
        let payload = output[markerRange.upperBound...]
        var fragments = payload.split(separator: Self.entryTerminator, omittingEmptySubsequences: false)
        // The last fragment is never NUL-terminated (empty when the payload ends with NUL).
        fragments.removeLast()
        var variables: [String: String] = [:]
        for fragment in fragments {
            if let (name, value) = Self.entry(from: fragment) {
                variables[name] = value
            }
        }
        guard !variables.isEmpty else { throw .noEntries }
        return variables
    }

    private static func entry(from bytes: Data) -> (String, String)? {
        guard let text = String(data: bytes, encoding: .utf8),
              let separator = text.firstIndex(of: nameValueSeparator),
              separator != text.startIndex
        else { return nil }
        return (String(text[..<separator]), String(text[text.index(after: separator)...]))
    }
}
