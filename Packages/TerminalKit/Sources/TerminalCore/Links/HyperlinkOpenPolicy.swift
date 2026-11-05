import Foundation

/// Decides what a click on a terminal link does (ADR 0031 D9, ADR 0032, TE-SEC-03, DECISIONS 2026-11-04 Q5). Pure:
/// no I/O, nothing is opened here.
///
/// In this order:
/// 1. Not a ⌘-click → `.ignore(.notCommandClick)`.
/// 2. Over `TerminalLimits.maxHyperlinkURIBytes` (2048) UTF-8 bytes → `.tooLong`; empty, or holding whitespace, a
///    control or a format character → `.characters`; a `%` not followed by two hex digits, not parseable by
///    `URLComponents`, or without a scheme → `.malformed`.
/// 3. `http` / `https` (any case) with a non-empty host → `.openWeb(URL)`; without a host → `.host`.
/// 4. `file` (any case) with an empty host, `localhost` or one of `localHostNames` (any case; else `.host`) and a path
///    that is absolute after percent-decoding, valid UTF-8 and free of controls (else `.path`). The path is
///    standardized lexically (`.` and `..` removed, never above `/`). Inside `projectRoot` (by whole path
///    components, so `/a/bc` is not inside `/a/b`; the root itself counts as inside) → `.openInEditor(path:)`;
///    otherwise, or with no project root → `.revealInFinder(path:)`.
/// 5. Any other scheme (`javascript:`, `data:`, `ssh:`, `x-man-page:`, `vscode:`, …) → `.scheme`.
///
/// Symlinks are not resolved here: the caller (the view layer) resolves them before acting, so a link inside the
/// project that points outside it is revealed, not opened.
public enum HyperlinkOpenPolicy {
    private static let webSchemes: Set<String> = ["http", "https"]
    private static let fileScheme = "file"

    public static func decide(
        uri: String,
        isCommandClick: Bool,
        projectRoot: String?,
        localHostNames: [String]
    ) -> HyperlinkOpenDecision {
        guard isCommandClick else {
            return .ignore(.notCommandClick)
        }
        if let reason = textProblem(uri) {
            return .ignore(reason)
        }
        guard let components = URLComponents(string: uri), let scheme = components.scheme?.lowercased() else {
            return .ignore(.malformed)
        }
        if webSchemes.contains(scheme) {
            guard let host = components.host, !host.isEmpty else {
                return .ignore(.host)
            }
            guard let url = components.url else {
                return .ignore(.malformed)
            }
            return .openWeb(url)
        }
        guard scheme == fileScheme else {
            return .ignore(.scheme)
        }
        return fileDecision(components, projectRoot: projectRoot, localHostNames: localHostNames)
    }

    /// The length and character rules.
    private static func textProblem(_ uri: String) -> HyperlinkIgnoreReason? {
        if uri.utf8.count > TerminalLimits.maxHyperlinkURIBytes {
            return .tooLong
        }
        let hasBadScalar = uri.unicodeScalars.contains { scalar in
            let category = scalar.properties.generalCategory
            return scalar.properties.isWhitespace || category == .control || category == .format
        }
        if uri.isEmpty || hasBadScalar {
            return .characters
        }
        return hasMalformedEscape(uri) ? .malformed : nil
    }

    /// True when a `%` is not followed by two hex digits. Checked here because `URLComponents` on newer systems
    /// percent-encodes such a `%` instead of rejecting the link, which would turn `%ZZ` into a literal file name.
    private static func hasMalformedEscape(_ uri: String) -> Bool {
        let bytes = Array(uri.utf8)
        for (index, byte) in bytes.enumerated() where byte == percent {
            guard index + escapeLength <= bytes.count,
                  bytes[index + 1 ..< index + escapeLength].allSatisfy(isHexDigit)
            else {
                return true
            }
        }
        return false
    }

    private static let percent = UInt8(ascii: "%")
    /// `%` plus two hex digits.
    private static let escapeLength = 3

    private static func isHexDigit(_ byte: UInt8) -> Bool {
        Character(Unicode.Scalar(byte)).isHexDigit
    }

    private static func fileDecision(
        _ components: URLComponents,
        projectRoot: String?,
        localHostNames: [String]
    ) -> HyperlinkOpenDecision {
        guard LocalFilePath.isLocalHost(components.host ?? "", localHostNames: localHostNames) else {
            return .ignore(.host)
        }
        guard let decoded = LocalFilePath.decodedPath(components.percentEncodedPath) else {
            return .ignore(.path)
        }
        let path = LocalFilePath.standardized(decoded)
        if let projectRoot, LocalFilePath.isInside(path, root: projectRoot) {
            return .openInEditor(path: path)
        }
        return .revealInFinder(path: path)
    }
}
