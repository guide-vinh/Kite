import Foundation

/// The terminal's name and version for XTVERSION (`CSI > q`), TE-SEQ-25. The host passes them in (from its bundle);
/// TerminalCore never reads them itself.
///
/// Both fields are filtered when the identity is made: only printable ASCII (0x20–0x7E) except `\` is kept, and each
/// is cut to `TerminalLimits.maxIdentityFieldLength` characters. So a bad bundle string can never put ESC, BEL, a
/// string terminator or anything else into the reply.
public struct TerminalIdentity: Sendable, Equatable {
    public let name: String
    public let version: String

    public init(name: String, version: String) {
        self.name = Self.filtered(name)
        self.version = Self.filtered(version)
    }

    private static let printableFirst: UInt32 = 0x20
    private static let printableLast: UInt32 = 0x7E
    private static let backslash: Unicode.Scalar = "\\"

    private static func filtered(_ text: String) -> String {
        var result = String.UnicodeScalarView()
        for scalar in text.unicodeScalars where result.count < TerminalLimits.maxIdentityFieldLength {
            if (printableFirst ... printableLast).contains(scalar.value), scalar != backslash {
                result.append(scalar)
            }
        }
        return String(result)
    }
}
