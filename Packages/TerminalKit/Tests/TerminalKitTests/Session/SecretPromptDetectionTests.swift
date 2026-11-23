import CoreKit
import Darwin
import Foundation
@testable import TerminalKit
import Testing

/// FR-TERM-88: both engines read a secret prompt from the real PTY's termios: a no-echo `read` on the system `sh` (as
/// KX-PW's prompt) is one; the shell's own prompt, the line after it and a non-canonical no-echo program are not.
@MainActor
@Suite(.timeLimit(ObservedChange.hangGuard))
struct SecretPromptDetectionTests {
    @Test func echoOffInCanonicalModeIsTheOnlySecretPrompt() {
        let echo = tcflag_t(ECHO)
        let canonical = tcflag_t(ICANON)
        #expect(PTYSecretPrompt.isSecretPrompt(localFlags: canonical))
        #expect(!PTYSecretPrompt.isSecretPrompt(localFlags: canonical | echo))
        #expect(!PTYSecretPrompt.isSecretPrompt(localFlags: echo))
        #expect(!PTYSecretPrompt.isSecretPrompt(localFlags: 0))
        #expect(!PTYSecretPrompt.read(descriptor: -1))
    }

    @Test func theKiteEngineSeesANoEchoRead() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        defer { session.terminate() }
        try await KiteSessionTestSupport.startAndWait(session)
        try await Self.expectSecretPromptCycle(of: session, in: directory)
        session.terminate()
        #expect(!session.isAtSecretPrompt)
    }

    @Test func theSwiftTermEngineSeesANoEchoRead() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try TerminalTestSupport.makeSession(
            TerminalTestSupport.isolatedConfiguration(directory: directory, shell: TerminalTestSupport.systemShell())
        )
        defer { session.terminate() }
        #expect(!session.isAtSecretPrompt)
        try session.start()
        try await Self.expectSecretPromptCycle(of: session, in: directory)
        session.terminate()
        #expect(!session.isAtSecretPrompt)
    }

    @Test func aNonCanonicalNoEchoProgramIsNotASecretPrompt() async throws {
        let directory = try TerminalTestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) } // test cleanup; failure is harmless
        let session = try KiteSessionTestSupport.shellSession(in: directory)
        defer { session.terminate() }
        try await KiteSessionTestSupport.startAndWait(session)
        let marker = try Self.markerPath(in: directory, name: "raw")
        session.typeLine("stty -echo -icanon; : > '\(marker)'; sleep 30")
        #expect(try await TerminalTestSupport.waitUntil { FileManager.default.fileExists(atPath: marker) })
        #expect(!session.isAtSecretPrompt)
    }

    /// The shell's prompt is not a secret prompt; a no-echo `read` is, until a line is typed; then it is not again.
    private static func expectSecretPromptCycle(of session: some TerminalSession, in directory: URL) async throws {
        let done = try markerPath(in: directory, name: "done")
        let ready = try markerPath(in: directory, name: "ready")
        session.typeLine(": > '\(ready)'")
        try #require(try await TerminalTestSupport.waitUntil { FileManager.default.fileExists(atPath: ready) })
        #expect(!session.isAtSecretPrompt)
        session.typeLine("stty -echo; IFS= read -r line; stty echo; : > '\(done)'")
        let entered = try await TerminalTestSupport.waitUntil { session.isAtSecretPrompt }
        #expect(entered)
        session.typeLine("not-a-real-secret")
        let finished = try await TerminalTestSupport.waitUntil { FileManager.default.fileExists(atPath: done) }
        try #require(finished)
        let left = try await TerminalTestSupport.waitUntil { !session.isAtSecretPrompt }
        #expect(left)
    }

    private static func markerPath(in directory: URL, name: String) throws -> String {
        try TerminalTestSupport.physicalPath(of: directory) + "/" + name
    }
}
