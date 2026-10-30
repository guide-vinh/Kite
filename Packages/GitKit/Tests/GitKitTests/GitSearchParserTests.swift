import CoreKit
@testable import GitKit
import Testing

/// Fixture output for `GitGrepOutputParser` and `GitLsFilesOutputParser`.
struct GitSearchParserTests {
    /// One `git grep --null -n --column` record.
    private func record(_ path: String, _ line: Int, _ column: Int, _ text: String) -> [UInt8] {
        Array(path.utf8) + [0] + Array("\(line)".utf8) + [0] + Array("\(column)".utf8) + [0] + Array(text.utf8) + [10]
    }

    @Test func grepRecordsWithSpacesUnicodeNewlineColonsAndEmptyText() throws {
        let output = record("dir with space/tệp.txt", 12, 3, "a:b: c")
            + record("new\nline.txt", 1, 1, "foo")
            + record("colon:name.txt", 7, 2, "")
            + record("b.txt", 300, 15, "key: value: foo")

        #expect(try GitGrepOutputParser.records(output) == [
            GitGrepRecord(path: "dir with space/tệp.txt", line: 12, byteColumn: 3, text: "a:b: c"),
            GitGrepRecord(path: "new\nline.txt", line: 1, byteColumn: 1, text: "foo"),
            GitGrepRecord(path: "colon:name.txt", line: 7, byteColumn: 2, text: ""),
            GitGrepRecord(path: "b.txt", line: 300, byteColumn: 15, text: "key: value: foo"),
        ])
    }

    @Test func grepCRLFLineLosesOnlyTheCarriageReturn() throws {
        let output = record("crlf.txt", 2, 1, "foo\r") + record("cr.txt", 1, 1, "a\rb")
        #expect(try GitGrepOutputParser.records(output).map(\.text) == ["foo", "a\rb"])
    }

    @Test func grepTextMayContainNul() throws {
        let output = Array("a\u{0}1\u{0}1\u{0}x".utf8) + [0] + Array("y\n".utf8)
        #expect(try GitGrepOutputParser.records(output).map(\.text) == ["x\u{0}y"])
    }

    /// Output cut at the byte limit: every cut point inside the last record (including inside a path with a newline)
    /// drops just that record; the same bytes without `isTruncated` are malformed.
    @Test func grepTruncatedOutputDropsOnlyTheIncompleteLastRecord() throws {
        let complete = record("a.txt", 1, 1, "foo") + record("b c.txt", 22, 3, "x foo")
        let last = record("new\nline.txt", 345, 12, "the last foo")
        for cut in 1 ..< last.count {
            let output = complete + last.prefix(cut)
            #expect(try GitGrepOutputParser.records(output, isTruncated: true).map(\.path) == ["a.txt", "b c.txt"])
            #expect(throws: GitError.self) {
                try GitGrepOutputParser.records(output)
            }
        }
        #expect(try GitGrepOutputParser.records(complete + last, isTruncated: true).count == 3)
    }

    @Test func grepEmptyOutputIsNoRecords() throws {
        #expect(try GitGrepOutputParser.records([]).isEmpty)
    }

    @Test func grepNonUTF8PathIsSkipped() throws {
        let bad: [UInt8] = [0x66, 0xFF] + [0] + Array("1".utf8) + [0] + Array("1".utf8) + [0] + Array("foo".utf8) + [10]
        let output = bad + record("ok.txt", 1, 1, "foo")
        #expect(try GitGrepOutputParser.records(output).map(\.path) == ["ok.txt"])
    }

    @Test(arguments: [
        Array("a\u{0}1\u{0}1\u{0}foo".utf8), // no LF
        Array("a\u{0}x\u{0}1\u{0}foo\n".utf8), // line not a number
        Array("a\u{0}1\u{0}\u{0}foo\n".utf8), // empty column
        Array("a\u{0}0\u{0}1\u{0}foo\n".utf8), // line 0
        Array("a\u{0}1\u{0}foo\n".utf8), // column missing
        Array("a.txt\n".utf8), // no fields
    ])
    func grepMalformedOutputFails(_ output: [UInt8]) {
        #expect(throws: GitError.self) {
            try GitGrepOutputParser.records(output)
        }
    }

    @Test func lsFilesKeepsListedFilesMinusRemovedOnes() throws {
        let output = Array("H a b.txt\u{0}? new\nfile\u{0}H gone\u{0}R gone\u{0}M c\u{0}M c\u{0}S sparse\u{0}".utf8)
        #expect(try GitLsFilesOutputParser.presentEntries(output).files == ["a b.txt", "new\nfile", "c", "sparse"])
    }

    /// `--others` lists an untracked nested repository as `nested/`: a directory, never a file.
    @Test func lsFilesEntryWithTrailingSlashIsADirectory() throws {
        let listing = try GitLsFilesOutputParser.presentEntries(Array("? nested/\u{0}H a.txt\u{0}".utf8))
        #expect(listing == GitLsFilesListing(files: ["a.txt"], directories: ["nested"]))
    }

    @Test func lsFilesListedDirectoryBecomesOneFolderEntry() {
        let entries = GitLsFilesEnumerator.entries(
            files: ["a.txt", "nested/inner.txt"], directories: ["nested", "deep/repo", ".hidden-repo"], below: "",
            includeHidden: false
        )
        #expect(entries.count == 5)
        #expect(Set(entries) == [
            IndexedEntry(relativePath: "a.txt", isDirectory: false),
            IndexedEntry(relativePath: "nested/inner.txt", isDirectory: false),
            IndexedEntry(relativePath: "nested", isDirectory: true),
            IndexedEntry(relativePath: "deep/repo", isDirectory: true),
            IndexedEntry(relativePath: "deep", isDirectory: true),
        ])
    }

    @Test func lsFilesEmptyOutput() throws {
        #expect(try GitLsFilesOutputParser.presentEntries([]) == GitLsFilesListing())
    }

    @Test(arguments: [
        Array("Ha\u{0}".utf8), // no space after the tag
        Array("H \u{0}".utf8), // empty path
        Array("H a".utf8), // not NUL-terminated
    ])
    func lsFilesMalformedOutputFails(_ output: [UInt8]) {
        #expect(throws: GitError.self) {
            try GitLsFilesOutputParser.presentEntries(output)
        }
    }

    @Test func lsFilesFoldersDerivedBelowTheRequestedFolder() {
        let entries = GitLsFilesEnumerator.entries(
            files: ["src/a/b.swift", "src/a/c.swift", "src/.hidden/d", "top.txt"], below: "src", includeHidden: false
        )
        #expect(Set(entries) == [
            IndexedEntry(relativePath: "src/a/b.swift", isDirectory: false),
            IndexedEntry(relativePath: "src/a/c.swift", isDirectory: false),
            IndexedEntry(relativePath: "src/a", isDirectory: true),
        ])
    }
}
