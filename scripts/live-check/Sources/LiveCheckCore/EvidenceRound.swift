import Foundation

/// The live-check round whose evidence folder a run writes: `build/evidence/<round>/<yyyyMMdd-HHmm>/`. The default is
/// the current round (LC2); `--round LC1` keeps LC1's folder reachable. A round is a short name of ASCII letters and
/// digits (it becomes one path component).
public enum EvidenceRound {
    public static let current = "LC2"
    public static let maxLength = 16

    /// The round name, or `UsageError.badRound`.
    public static func validated(_ text: String) throws -> String {
        guard !text.isEmpty, text.count <= maxLength,
              text.unicodeScalars.allSatisfy({ $0.isASCII && CharacterSet.alphanumerics.contains($0) })
        else { throw UsageError.badRound(text) }
        return text
    }
}
