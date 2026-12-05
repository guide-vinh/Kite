import CoreKit
@testable import GitKit
import Testing

/// `IndexEntryKind.parse` on `git ls-files --stage -z` fixtures.
struct IndexEntryKindTests {
    private static let object = String(repeating: "a", count: 40)

    private func parse(_ entries: [String]) throws -> IndexEntryKind {
        try IndexEntryKind.parse(Array(entries.map { $0 + "\0" }.joined().utf8))
    }

    @Test func emptyIsOrdinary() throws {
        #expect(try parse([]) == .ordinary)
    }

    @Test func stageZeroFileIsOrdinary() throws {
        #expect(try parse(["100644 \(Self.object) 0\tname with space.txt"]) == .ordinary)
    }

    @Test func conflictStagesAreConflicted() throws {
        #expect(try parse([
            "100644 \(Self.object) 1\tf.txt", "100644 \(Self.object) 2\tf.txt", "100644 \(Self.object) 3\tf.txt",
        ]) == .conflicted)
    }

    @Test func gitlinkIsSubmodule() throws {
        #expect(try parse(["160000 \(Self.object) 0\tvendor/lib"]) == .submodule)
    }

    @Test func malformedEntriesFail() {
        #expect(throws: GitError.parseFailed(detail: "ls-files stage entry without path")) {
            try parse(["100644 \(Self.object) 0 f.txt"])
        }
        #expect(throws: GitError.parseFailed(detail: "ls-files stage entry fields")) {
            try parse(["100644 \(Self.object)\tf.txt"])
        }
    }
}
