import CoreKit
import Testing

/// `GitFileChange` keeps the exact path bytes and derives the display strings from them.
struct GitFileChangeTests {
    @Test func stringInitStoresUTF8Bytes() {
        let change = GitFileChange(
            path: "t\u{E0}i li\u{1EC7}u.md", originalPath: "old name.md", indexStatus: .renamed,
            worktreeStatus: .unmodified, kind: .renamedOrCopied, isSubmodule: false
        )
        #expect(change.pathBytes == Array("t\u{E0}i li\u{1EC7}u.md".utf8))
        #expect(change.originalPathBytes == Array("old name.md".utf8))
    }

    @Test func byteInitWithValidUTF8EqualsStringInit() {
        let bytes = GitFileChange(
            pathBytes: Array("a b.txt".utf8), originalPathBytes: nil, indexStatus: .unmodified,
            worktreeStatus: .modified, kind: .ordinary, isSubmodule: false
        )
        let string = GitFileChange(
            path: "a b.txt", originalPath: nil, indexStatus: .unmodified,
            worktreeStatus: .modified, kind: .ordinary, isSubmodule: false
        )
        #expect(bytes == string)
        #expect(bytes.originalPath == nil)
    }

    @Test func byteInitWithInvalidUTF8DecodesLossily() {
        let path: [UInt8] = Array("bad".utf8) + [0xC3, 0x28]
        let original: [UInt8] = [0xFF] + Array("x".utf8)
        let change = GitFileChange(
            pathBytes: path, originalPathBytes: original, indexStatus: .renamed,
            worktreeStatus: .unmodified, kind: .renamedOrCopied, isSubmodule: false
        )
        #expect(change.path == "bad\u{FFFD}(")
        #expect(change.originalPath == "\u{FFFD}x")
        #expect(change.pathBytes == path)
        #expect(change.originalPathBytes == original)
    }
}
