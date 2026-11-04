import CoreKit
import Foundation
import GitKit
import Testing

/// `CLIGitService.status` against real git with a path that is not valid UTF-8.
///
/// APFS rejects such file names (`EILSEQ`), so the file cannot exist on disk. Instead the path is staged straight
/// into the index: `git apply --cached` of a patch whose C-quoted header (`"b/bad\303(.txt"`) git unquotes to the
/// raw bytes. Status then reports the path as added in the index and deleted in the worktree.
struct CLIGitServiceInvalidUTF8Tests {
    /// `bad` + 0xC3 0x28 + `.txt`, the bytes the quoted name `bad\303(.txt` stands for.
    private static let pathBytes: [UInt8] = Array("bad".utf8) + [0xC3, 0x28] + Array(".txt".utf8)
    private static let quotedName = #"bad\303(.txt"#
    private static let patch = [
        #"diff --git "a/\#(quotedName)" "b/\#(quotedName)""#,
        "new file mode 100644",
        "--- /dev/null",
        #"+++ "b/\#(quotedName)""#,
        "@@ -0,0 +1 @@",
        "+x",
    ].map { $0 + "\n" }.joined()

    @Test func statusKeepsRawBytesOfInvalidPath() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let repository = try await sandbox.makeRepository("invalid-utf8")
        let patchFile = try sandbox.write("staged.patch", Self.patch, in: sandbox.directory)
        try await sandbox.git(["apply", "--cached", patchFile.path], in: repository)
        try sandbox.write("valid.txt", "v\n", in: repository)

        let result = try await sandbox.makeService().status(at: repository)

        let staged = GitFileChange(
            pathBytes: Self.pathBytes, originalPathBytes: nil, indexStatus: .added,
            worktreeStatus: .deleted, kind: .ordinary, isSubmodule: false
        )
        #expect(result.status.changes == [staged, .untracked("valid.txt")])
        #expect(result.status.changes.first?.path == "bad\u{FFFD}(.txt")
    }
}
