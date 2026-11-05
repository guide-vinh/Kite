@testable import TerminalCore
import Testing

/// OSC 7 working directory (TE-SEQ-30, TE-SEC-09, brief T7 round B item 1).
struct WorkingDirectoryTests {
    private static let configuration = TerminalEmulatorConfiguration(localHostNames: ["Kite-Mac.local"])

    private static func emulator(_ uri: String) -> TerminalEmulator {
        OSCInput.emulator(OSCInput.st("7;" + uri), configuration: configuration)
    }

    @Test(arguments: [
        ("file:///tmp/project", "/tmp/project"),
        ("file://localhost/tmp/a%20b", "/tmp/a b"),
        ("FILE://LOCALHOST/tmp", "/tmp"),
        ("file://kite-mac.LOCAL/Users/x/Ti%E1%BA%BFng", "/Users/x/Tiếng"),
        ("file:///tmp/dir?query#fragment", "/tmp/dir"),
        ("file:///", "/"),
    ])
    func acceptedURIsSetThePath(uri: String, path: String) {
        var emulator = Self.emulator(uri)
        #expect(emulator.workingDirectory == path)
        #expect(emulator.takeHostChanges() == TerminalHostChanges(workingDirectoryChanged: true))
        #expect(emulator.ignoredSequenceCount == 0)
        #expect(emulator.unhandledSequenceCount == 0)
    }

    @Test(arguments: [
        "file://evil.example/tmp", // foreign host
        "file://localhost.evil/tmp",
        "http://localhost/tmp", // not file
        "file:/tmp", // no authority
        "file://localhost", // no path
        "file://localhost/tmp/%ZZ", // malformed escape
        "file://localhost/tmp/%FF%FE", // not UTF-8 after decoding
        "file://localhost/tmp/%1B[31m", // ESC after decoding
        "file://localhost/tmp/%C2%9B", // C1 after decoding
        "file://localhost/tmp/%7F", // DEL after decoding
        "relative/path",
        "",
    ])
    func rejectedURIsAreIgnored(uri: String) {
        var emulator = Self.emulator(uri)
        #expect(emulator.workingDirectory == nil)
        #expect(emulator.takeHostChanges() == TerminalHostChanges())
        #expect(emulator.ignoredSequenceCount == 1)
    }

    @Test func pathOverTheLimitIsIgnoredAndAtTheLimitAccepted() {
        let atLimit = "/" + String(repeating: "a", count: TerminalLimits.maxWorkingDirectoryBytes - 1)
        #expect(Self.emulator("file://" + atLimit).workingDirectory == atLimit)
        #expect(Self.emulator("file://" + atLimit + "b").workingDirectory == nil)
    }

    @Test func invalidUTF8PayloadIsIgnored() {
        let emulator = OSCInput.emulator(OSCInput.raw(Array("7;file:///tmp/".utf8) + [0xFF]))
        #expect(emulator.workingDirectory == nil)
        #expect(emulator.ignoredSequenceCount == 1)
    }

    @Test func sameDirectoryIsNoChangeAndRejectedOneKeepsTheOld() {
        var emulator = Self.emulator("file:///a")
        _ = emulator.takeHostChanges()
        emulator.feed(OSCInput.st("7;file:///a") + OSCInput.st("7;file://evil/b"))
        #expect(emulator.workingDirectory == "/a")
        #expect(emulator.takeHostChanges() == TerminalHostChanges())
        emulator.feed(OSCInput.bel("7;file:///b"))
        #expect(emulator.takeHostChanges().workingDirectoryChanged)
        #expect(emulator.workingDirectory == "/b")
    }
}
