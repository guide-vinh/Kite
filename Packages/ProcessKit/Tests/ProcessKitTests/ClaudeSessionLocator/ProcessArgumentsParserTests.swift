import Foundation
@testable import ProcessKit
import Testing

/// RCRESUME: `argv` from a `KERN_PROCARGS2` buffer (argc, the path, padding, the arguments, then the environment,
/// which is never returned).
struct ProcessArgumentsParserTests {
    private static func buffer(argc: Int32, strings: [String], padding: Int = 3) -> [UInt8] {
        var bytes = withUnsafeBytes(of: argc) { Array($0) }
        bytes += Array("/opt/invented/claude".utf8) + [0] + [UInt8](repeating: 0, count: padding)
        for string in strings {
            bytes += Array(string.utf8) + [0]
        }
        return bytes + [0]
    }

    @Test func readsEveryArgumentAndNoEnvironment() {
        let words = ["claude", "--remote-control", "Dự án hub", "--add-dir", "/tmp/a b"]
        let buffer = Self.buffer(argc: 5, strings: words + ["HOME=/Users/invented", "SECRET=x"])
        #expect(ProcessArgumentsParser.arguments(in: buffer) == words)
    }

    @Test func aTruncatedBufferReadsNothing() {
        let buffer = Self.buffer(argc: 4, strings: ["claude", "--add-dir"])
        #expect(ProcessArgumentsParser.arguments(in: Array(buffer.dropLast(2))) == nil)
    }

    @Test func malformedBuffersReadNothing() {
        #expect(ProcessArgumentsParser.arguments(in: []) == nil)
        #expect(ProcessArgumentsParser.arguments(in: [1, 0, 0]) == nil)
        #expect(ProcessArgumentsParser.arguments(in: Self.buffer(argc: -1, strings: ["claude"])) == nil)
        #expect(ProcessArgumentsParser.arguments(in: Self.buffer(argc: 1_000_000, strings: ["claude"])) == nil)
    }

    @Test func anArgumentThatIsNotUTF8ReadsNothing() {
        var buffer = Self.buffer(argc: 2, strings: ["claude", "x"])
        let index = buffer.lastIndex(of: UInt8(ascii: "x")) ?? 0
        buffer[index] = 0xFF
        #expect(ProcessArgumentsParser.arguments(in: buffer) == nil)
    }
}
