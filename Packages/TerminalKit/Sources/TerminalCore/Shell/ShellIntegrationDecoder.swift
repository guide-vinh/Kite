import Foundation

/// Decodes shell integration OSC payloads into marks (FR-TERM-19, brief 49 Peer 1). Pure; never logs.
///
/// - OSC 133 (FinalTerm semantic prompts): `A[;options]`, `C[;options]`, `D[;<exit>]`. Any program may send these;
///   they only mark rows.
/// - OSC 633 (VS Code's marks, as Kite's zsh script sends them): `A`, `C;<nonce>`, `D;[<exit>];<nonce>` and
///   `E;<escaped command>;<nonce>`. `C`, `D` and `E` are accepted only with the session's nonce (compared in constant
///   time; brief 49 fix round 2, N1), so a replayed recording (`cat` of a saved session) or a remote shell's own
///   VS Code marks cannot add, start or finish commands. The nonce is not secret from the user's own processes
///   (`ps eww` can read the shell's start environment), so this is no defence against a local program. Escaping as
///   VS Code: `\\` is a backslash, `\xHH` the byte `HH`; any other backslash makes the mark malformed. A command of
///   more than `TerminalLimits.maxShellCommandBytes` bytes, or one that is empty, is dropped.
///
/// Every other letter, and every malformed payload, decodes to `nil`.
public struct ShellIntegrationDecoder: Sendable {
    /// OSC number of the semantic prompt marks.
    public static let semanticPromptNumber = 133
    /// OSC number of VS Code's shell integration marks, which Kite's script also sends.
    public static let shellIntegrationNumber = 633

    static let separator = UInt8(ascii: ";")
    private static let promptStartLetter = UInt8(ascii: "A")
    private static let commandStartLetter = UInt8(ascii: "C")
    private static let commandFinishedLetter = UInt8(ascii: "D")
    private static let commandLineLetter = UInt8(ascii: "E")
    /// `E;<command>;<nonce>`.
    private static let commandLineFieldCount = 3

    private let nonce: [UInt8]

    /// - Parameter nonce: the session's nonce; empty accepts no `E` mark.
    public init(nonce: String) {
        self.nonce = Array(nonce.utf8)
    }

    /// The mark of the OSC `number` with `payload` (the bytes after `number;`), or `nil`.
    public func decode(number: Int, payload: ArraySlice<UInt8>) -> ShellIntegrationMark? {
        switch number {
        case Self.semanticPromptNumber:
            Self.semanticPromptMark(payload)
        case Self.shellIntegrationNumber:
            switch payload.first ?? 0 {
            case Self.commandLineLetter:
                commandLine(payload)
            case Self.commandStartLetter, Self.commandFinishedLetter:
                signedMark(payload)
            default:
                Self.basicMark(payload, allowsOptions: false)
            }
        default:
            nil
        }
    }

    /// The mark of an OSC 133 payload (options after `A` and `C` are allowed and ignored), or `nil`.
    public static func semanticPromptMark(_ payload: ArraySlice<UInt8>) -> ShellIntegrationMark? {
        basicMark(payload, allowsOptions: true)
    }

    /// `A`, `C` or `D[;<exit>]`. Without `allowsOptions`, `A` and `C` must stand alone.
    private static func basicMark(_ payload: ArraySlice<UInt8>, allowsOptions: Bool) -> ShellIntegrationMark? {
        guard let letter = payload.first else {
            return nil
        }
        let rest = payload.dropFirst()
        guard rest.isEmpty || rest.first == separator else {
            return nil
        }
        switch letter {
        case promptStartLetter:
            return allowsOptions || rest.isEmpty ? .promptStart : nil
        case commandStartLetter:
            return allowsOptions || rest.isEmpty ? .commandStart : nil
        case commandFinishedLetter:
            return commandFinished(rest.dropFirst())
        default:
            return nil
        }
    }

    /// `D` with its optional exit status: empty → no status; otherwise an optional `-` and decimal digits that fit
    /// in `Int32`, else malformed.
    private static func commandFinished(_ field: ArraySlice<UInt8>) -> ShellIntegrationMark? {
        guard !field.isEmpty else {
            return .commandFinished(exit: nil)
        }
        guard let text = String(bytes: field, encoding: .ascii),
              text.allSatisfy({ $0 == "-" || $0.isASCII && $0.isNumber }),
              let exit = Int32(text)
        else {
            return nil
        }
        return .commandFinished(exit: exit)
    }

    /// `C;<nonce>` or `D;[<exit>];<nonce>` with the right nonce: the mark without its nonce field.
    private func signedMark(_ payload: ArraySlice<UInt8>) -> ShellIntegrationMark? {
        guard let separator = payload.lastIndex(of: Self.separator),
              Self.constantTimeEqual(payload[payload.index(after: separator)...], nonce)
        else {
            return nil
        }
        return Self.basicMark(payload[..<separator], allowsOptions: false)
    }

    /// `E;<escaped command>;<nonce>` with exactly three fields and the right nonce.
    private func commandLine(_ payload: ArraySlice<UInt8>) -> ShellIntegrationMark? {
        let fields = payload.split(separator: Self.separator, omittingEmptySubsequences: false)
        guard fields.count == Self.commandLineFieldCount, fields[0].count == 1,
              Self.constantTimeEqual(fields[2], nonce),
              let bytes = ShellIntegrationUnescaper.unescape(fields[1], limit: TerminalLimits.maxShellCommandBytes),
              !bytes.isEmpty
        else {
            return nil
        }
        return .commandLine(String(decoding: bytes, as: UTF8.self))
    }

    /// True when `candidate` equals `expected` (non-empty); the time taken depends only on the lengths.
    static func constantTimeEqual(_ candidate: ArraySlice<UInt8>, _ expected: [UInt8]) -> Bool {
        guard !expected.isEmpty, candidate.count == expected.count else {
            return false
        }
        var difference: UInt8 = 0
        for (left, right) in zip(candidate, expected) {
            difference |= left ^ right
        }
        return difference == 0
    }
}
