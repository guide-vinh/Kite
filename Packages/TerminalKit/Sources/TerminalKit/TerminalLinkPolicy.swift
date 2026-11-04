import Foundation

/// Decides whether a link from the terminal (an OSC 8 hyperlink or a detected URL) may be opened.
///
/// A link opens only on a ⌘-click, and only when it is an `http` / `https` URL with a non-empty host, at most
/// `TerminalKitLimits.maxLinkLength` UTF-8 bytes, without whitespace or control characters. Everything else is
/// ignored, `file` URLs included (opening a local file can run code: apps, `.command`, `.terminal`, `.pkg`, …).
public struct TerminalLinkPolicy: Sendable {
    /// Schemes that may be opened (compared lower-cased).
    private static let openableSchemes: Set<String> = ["http", "https"]
    private static let schemeSeparator: Character = ":"
    private static let schemeTrailingCharacters = CharacterSet(charactersIn: "+-.")

    public init() {}

    public func decide(link: String, isCommandClick: Bool) -> TerminalLinkDecision {
        guard isCommandClick else {
            return .ignore(.notCommandClick)
        }
        guard !link.isEmpty else {
            return .ignore(.empty)
        }
        guard link.utf8.count <= TerminalKitLimits.maxLinkLength else {
            return .ignore(.tooLong)
        }
        guard !link.unicodeScalars.contains(where: Self.isForbidden) else {
            return .ignore(.invalidCharacter)
        }
        guard let scheme = Self.scheme(of: link) else {
            return .ignore(.missingScheme)
        }
        guard Self.openableSchemes.contains(scheme.lowercased()) else {
            return .ignore(.unsupportedScheme)
        }
        guard let components = URLComponents(string: link) else {
            return .ignore(.malformed)
        }
        guard let host = components.host, !host.isEmpty else {
            return .ignore(.missingHost)
        }
        guard let url = components.url else {
            return .ignore(.malformed)
        }
        return .open(url)
    }

    /// Whitespace (including newlines) and every control character (C0, DEL, C1, format controls).
    private static func isForbidden(_ scalar: Unicode.Scalar) -> Bool {
        if scalar.properties.isWhitespace {
            return true
        }
        switch scalar.properties.generalCategory {
        case .control, .format:
            return true
        default:
            return false
        }
    }

    /// The RFC 3986 scheme (`ALPHA *( ALPHA / DIGIT / "+" / "-" / "." )` before the first `:`), or `nil`.
    private static func scheme(of link: String) -> String? {
        guard let separator = link.firstIndex(of: schemeSeparator) else {
            return nil
        }
        let candidate = link[..<separator]
        guard let first = candidate.unicodeScalars.first, first.isASCII, first.properties.isAlphabetic else {
            return nil
        }
        let isValid = candidate.unicodeScalars.allSatisfy { scalar in
            scalar.isASCII && (scalar.properties.isAlphabetic || scalar.properties.numericType != nil
                || schemeTrailingCharacters.contains(scalar))
        }
        return isValid ? String(candidate) : nil
    }
}
