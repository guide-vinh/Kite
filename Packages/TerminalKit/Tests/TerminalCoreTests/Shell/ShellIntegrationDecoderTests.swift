@testable import TerminalCore
import Testing

/// `ShellIntegrationDecoder` (brief 49 Peer 1): every mark of OSC 133 and 633, VS Code's escaping, the nonce check,
/// malformed and oversize payloads.
struct ShellIntegrationDecoderTests {
    private static let nonce = "0123456789abcdef0123456789abcdef"
    private static let decoder = ShellIntegrationDecoder(nonce: nonce)

    private static func decode(_ number: Int, _ payload: String) -> ShellIntegrationMark? {
        decoder.decode(number: number, payload: Array(payload.utf8)[...])
    }

    private static func commandLine(_ escaped: String, nonce: String = nonce) -> ShellIntegrationMark? {
        decode(633, "E;" + escaped + ";" + nonce)
    }

    /// OSC 133 unsigned; OSC 633 `C` and `D` with the nonce as their last field (brief 49 fix round 2, N1).
    @Test(arguments: [133, 633])
    func basicMarksOfBothNumbers(number: Int) {
        let signature = number == 633 ? ";" + Self.nonce : ""
        #expect(Self.decode(number, "A") == .promptStart)
        #expect(Self.decode(number, "C" + signature) == .commandStart)
        #expect(Self.decode(number, "D" + signature) == .commandFinished(exit: nil))
        #expect(Self.decode(number, "D;" + signature) == .commandFinished(exit: nil))
        #expect(Self.decode(number, "D;0" + signature) == .commandFinished(exit: 0))
        #expect(Self.decode(number, "D;1" + signature) == .commandFinished(exit: 1))
        #expect(Self.decode(number, "D;130" + signature) == .commandFinished(exit: 130))
        #expect(Self.decode(number, "D;-1" + signature) == .commandFinished(exit: -1))
    }

    /// N1: a program's own (or a remote shell's) OSC 633 `C` / `D` without this session's nonce decode to nothing.
    @Test(arguments: ["C", "D", "D;0", "D;1", "C;wrongnonce", "D;1;wrongnonce", "D;1;", "C;"])
    func unsignedCommandMarksOf633DecodeToNothing(payload: String) {
        #expect(Self.decode(633, payload) == nil)
        #expect(ShellIntegrationDecoder(nonce: "").decode(number: 633, payload: Array(payload.utf8)[...]) == nil)
    }

    @Test func semanticPromptOptionsAreIgnored() {
        #expect(Self.decode(133, "A;k=s") == .promptStart)
        #expect(Self.decode(133, "C;cl=m") == .commandStart)
        #expect(Self.decode(633, "A;x") == nil)
    }

    @Test(arguments: ["D;abc", "D;1x", "D;--1", "D;-", "D;99999999999", "D;1;2", "D; 1", "AA", "Ax", ""])
    func malformedPayloadsDecodeToNothing(payload: String) {
        #expect(Self.decode(133, payload) == nil)
        #expect(Self.decode(633, payload) == nil)
    }

    @Test(arguments: ["B", "P;Cwd=/tmp", "F", "G", "H", "I", "J", "L", "N", "X;y"])
    func unknownLettersAreIgnored(payload: String) {
        #expect(Self.decode(633, payload) == nil)
    }

    @Test func otherOSCNumbersDecodeToNothing() {
        #expect(Self.decode(7, "A") == nil)
        #expect(Self.decode(634, "A") == nil)
    }

    @Test func commandLineWithTheNonce() {
        #expect(Self.commandLine("echo hi") == .commandLine("echo hi"))
    }

    @Test func escapesAreUndone() {
        #expect(Self.commandLine(#"a\\b"#) == .commandLine(#"a\b"#))
        #expect(Self.commandLine(#"a\x3bb"#) == .commandLine("a;b"))
        #expect(Self.commandLine(#"one\x0atwo"#) == .commandLine("one\ntwo"))
        #expect(Self.commandLine(#"tab\x09\x1B\x7f"#) == .commandLine("tab\t\u{1B}\u{7F}"))
        #expect(Self.commandLine("caf\u{E9} \u{1F600}") == .commandLine("caf\u{E9} \u{1F600}"))
    }

    @Test(arguments: [#"a\"#, #"a\q"#, #"a\x3"#, #"a\xg0"#, #"a\x"#])
    func malformedEscapesDropTheCommand(escaped: String) {
        #expect(Self.commandLine(escaped) == nil)
    }

    @Test func wrongMissingOrPartialNonceIsIgnored() {
        #expect(Self.commandLine("ls", nonce: "ffffffffffffffffffffffffffffffff") == nil)
        #expect(Self.commandLine("ls", nonce: "") == nil)
        #expect(Self.commandLine("ls", nonce: String(Self.nonce.dropLast())) == nil)
        #expect(Self.commandLine("ls", nonce: Self.nonce + "0") == nil)
        #expect(Self.decode(633, "E;ls") == nil)
        #expect(Self.decode(633, "E;ls;" + Self.nonce + ";extra") == nil)
        #expect(Self.decode(633, "E") == nil)
    }

    @Test func aSessionWithoutNonceAcceptsNoCommand() {
        let decoder = ShellIntegrationDecoder(nonce: "")
        #expect(decoder.decode(number: 633, payload: Array("E;ls;".utf8)[...]) == nil)
        #expect(decoder.decode(number: 633, payload: Array("A".utf8)[...]) == .promptStart)
    }

    @Test func emptyCommandIsDropped() {
        #expect(Self.commandLine("") == nil)
    }

    @Test func commandsOverTheLimitAreDroppedNotCut() {
        let limit = TerminalLimits.maxShellCommandBytes
        let atLimit = String(repeating: "a", count: limit)
        #expect(Self.commandLine(atLimit) == .commandLine(atLimit))
        #expect(Self.commandLine(atLimit + "a") == nil)
        let escapedOver = String(repeating: #"\x41"#, count: limit + 1)
        #expect(Self.commandLine(escapedOver) == nil)
    }

    @Test func nonceComparisonNeedsEqualLengthAndBytes() {
        let expected = Array("abc".utf8)
        #expect(ShellIntegrationDecoder.constantTimeEqual(Array("abc".utf8)[...], expected))
        #expect(!ShellIntegrationDecoder.constantTimeEqual(Array("abd".utf8)[...], expected))
        #expect(!ShellIntegrationDecoder.constantTimeEqual(Array("ab".utf8)[...], expected))
        #expect(!ShellIntegrationDecoder.constantTimeEqual([][...], []))
    }
}
