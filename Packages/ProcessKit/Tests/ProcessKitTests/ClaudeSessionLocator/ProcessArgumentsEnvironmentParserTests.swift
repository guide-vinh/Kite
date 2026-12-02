import Foundation
@testable import ProcessKit
import Testing

/// The `KERN_PROCARGS2` parser reads exactly `CLAUDE_CONFIG_DIR`, only from the environment section. Invented
/// buffers only.
struct ProcessArgumentsEnvironmentParserTests {
    private static let folder = "/Volumes/Invented/claude-config"

    /// A buffer as the kernel lays it out: argc, the executable path, NUL padding, the arguments, the environment,
    /// an empty string, then the system's own strings.
    static func buffer(
        arguments: [String], environment: [String], path: String = "/Applications/Invented/bin/agent",
        padding: Int = 3, systemStrings: [String] = ["executable_path=/Applications/Invented/bin/agent"]
    ) -> [UInt8] {
        var argc = Int32(arguments.count)
        var bytes = withUnsafeBytes(of: &argc) { Array($0) }
        bytes += Array(path.utf8) + [UInt8](repeating: 0, count: 1 + padding)
        for string in arguments + environment {
            bytes += Array(string.utf8) + [0]
        }
        bytes += [0]
        for string in systemStrings {
            bytes += Array(string.utf8) + [0]
        }
        return bytes
    }

    @Test func anOrdinaryBufferGivesTheFolder() {
        let bytes = Self.buffer(
            arguments: ["agent", "--resume"],
            environment: ["HOME=/Users/invented", "CLAUDE_CONFIG_DIR=\(Self.folder)", "TERM=xterm-256color"]
        )
        let folder = ProcessArgumentsEnvironmentParser.claudeConfigFolder(in: bytes)
        #expect(folder?.path(percentEncoded: false) == Self.folder + "/")
    }

    @Test func theFirstOfTwoValuesWins() {
        let bytes = Self.buffer(
            arguments: ["agent"], environment: ["CLAUDE_CONFIG_DIR=\(Self.folder)", "CLAUDE_CONFIG_DIR=/Other"]
        )
        #expect(ProcessArgumentsEnvironmentParser.claudeConfigFolder(in: bytes)?.lastPathComponent == "claude-config")
    }

    @Test(arguments: [
        ["HOME=/Users/invented", "TERM=xterm"],
        ["CLAUDE_CONFIG_DIR=relative/config"],
        ["CLAUDE_CONFIG_DIR=~/config"],
        ["CLAUDE_CONFIG_DIR="],
        ["XCLAUDE_CONFIG_DIR=\(folder)"],
        ["CLAUDE_CONFIG_DIRX=\(folder)"],
        ["CLAUDE_CONFIG_DIR"],
    ])
    func noUsableKeyGivesNothing(environment: [String]) {
        let bytes = Self.buffer(arguments: ["agent"], environment: environment)
        #expect(ProcessArgumentsEnvironmentParser.claudeConfigFolder(in: bytes) == nil)
    }

    @Test func anArgumentThatLooksLikeTheKeyNeverMatches() {
        let bytes = Self.buffer(
            arguments: ["env", "CLAUDE_CONFIG_DIR=\(Self.folder)", "agent"], environment: ["HOME=/Users/invented"]
        )
        #expect(ProcessArgumentsEnvironmentParser.claudeConfigFolder(in: bytes) == nil)
    }

    @Test func theSystemStringsAfterTheEnvironmentAreNotRead() {
        let bytes = Self.buffer(
            arguments: ["agent"], environment: ["HOME=/Users/invented"],
            systemStrings: ["CLAUDE_CONFIG_DIR=\(Self.folder)"]
        )
        #expect(ProcessArgumentsEnvironmentParser.claudeConfigFolder(in: bytes) == nil)
    }

    @Test func noPaddingAndNoArgumentsStillParse() {
        let bytes = Self.buffer(arguments: [], environment: ["CLAUDE_CONFIG_DIR=\(Self.folder)"], padding: 0)
        #expect(ProcessArgumentsEnvironmentParser.claudeConfigFolder(in: bytes) != nil)
    }

    @Test func aValueCutOffByTheBufferEndIsNotUsed() {
        let whole = Self.buffer(arguments: ["agent"], environment: ["CLAUDE_CONFIG_DIR=\(Self.folder)"])
        let cut = Array(whole.prefix(whole.count - 2 - Self.systemStringsLength - 1))
        #expect(ProcessArgumentsEnvironmentParser.claudeConfigFolder(in: cut) == nil)
    }

    @Test(arguments: [0, 2, 4, 6, 12])
    func aTruncatedHeadGivesNothing(length: Int) {
        let whole = Self.buffer(arguments: ["agent", "x"], environment: ["CLAUDE_CONFIG_DIR=\(Self.folder)"])
        #expect(ProcessArgumentsEnvironmentParser.claudeConfigFolder(in: Array(whole.prefix(length))) == nil)
    }

    @Test(arguments: [Int32(-1), Int32(99), Int32.max])
    func aWrongArgumentCountGivesNothing(argc: Int32) {
        var bytes = Self.buffer(arguments: ["agent"], environment: ["CLAUDE_CONFIG_DIR=\(Self.folder)"])
        var count = argc
        withUnsafeBytes(of: &count) { bytes.replaceSubrange(0 ..< 4, with: $0) }
        #expect(ProcessArgumentsEnvironmentParser.claudeConfigFolder(in: bytes) == nil)
    }

    @Test func invalidUTF8GivesNothing() throws {
        var bytes = Self.buffer(arguments: ["agent"], environment: ["CLAUDE_CONFIG_DIR=/Volumes/X"])
        let index = try #require(bytes.firstIndex(of: UInt8(ascii: "X")))
        bytes[index] = 0xFF
        #expect(ProcessArgumentsEnvironmentParser.claudeConfigFolder(in: bytes) == nil)
    }

    private static let systemStringsLength = "executable_path=/Applications/Invented/bin/agent".utf8.count + 1
}
