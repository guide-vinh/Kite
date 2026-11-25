import CoreKit
import Foundation
import GitKit
import Testing

/// `GitWorktreeListParser` against fixture output of `git worktree list --porcelain -z`.
struct GitWorktreeListParserTests {
    static let sha1 = "0123456789abcdef0123456789abcdef01234567"
    static let sha256 = String(repeating: "0123456789abcdef", count: 4)

    /// Attributes joined NUL-terminated, plus the record's closing NUL.
    private func record(_ attributes: String...) -> String {
        attributes.map { $0 + "\0" }.joined() + "\0"
    }

    private func parse(_ text: String) throws -> [GitWorktree] {
        try GitWorktreeListParser().parse(Data(text.utf8))
    }

    private func folder(_ path: String) -> URL {
        URL(fileURLWithPath: path, isDirectory: true)
    }

    @Test func mainAndLinked() throws {
        let output = record("worktree /p/app", "HEAD \(Self.sha1)", "branch refs/heads/main")
            + record("worktree /p/app-worktrees/feature-x", "HEAD \(Self.sha1)", "branch refs/heads/feature/x")
        let worktrees = try parse(output)
        let head = try GitCommitID(hex: Self.sha1)
        #expect(worktrees == [
            GitWorktree(path: folder("/p/app"), head: head, branch: "main", isMain: true),
            GitWorktree(path: folder("/p/app-worktrees/feature-x"), head: head, branch: "feature/x", isMain: false),
        ])
    }

    @Test func bareMainHasNoHead() throws {
        let output = record("worktree /p/app.git", "bare")
            + record("worktree /p/linked", "HEAD \(Self.sha1)", "branch refs/heads/side")
        let worktrees = try parse(output)
        #expect(worktrees[0] == GitWorktree(
            path: folder("/p/app.git"),
            head: nil,
            branch: nil,
            isMain: true,
            isBare: true
        ))
        #expect(worktrees[1].branch == "side")
        #expect(!worktrees[1].isMain)
    }

    @Test func detached() throws {
        let worktrees = try parse(record("worktree /p/app", "HEAD \(Self.sha1)", "detached"))
        #expect(worktrees[0].isDetached)
        #expect(worktrees[0].branch == nil)
        #expect(worktrees[0].head?.hex == Self.sha1)
    }

    @Test func lockedWithAndWithoutReason() throws {
        let output = record("worktree /p/app", "HEAD \(Self.sha1)", "branch refs/heads/main")
            + record("worktree /p/a", "HEAD \(Self.sha1)", "detached", "locked on a USB disk\nsecond line")
            + record("worktree /p/b", "HEAD \(Self.sha1)", "branch refs/heads/b", "locked")
        let worktrees = try parse(output)
        #expect(worktrees[1].isLocked)
        #expect(worktrees[1].lockReason == "on a USB disk\nsecond line")
        #expect(worktrees[2].isLocked)
        #expect(worktrees[2].lockReason == nil)
        #expect(!worktrees[0].isLocked)
    }

    @Test func prunable() throws {
        let output = record("worktree /p/app", "HEAD \(Self.sha1)", "branch refs/heads/main")
            + record(
                "worktree /gone/g",
                "HEAD \(Self.sha1)",
                "branch refs/heads/g",
                "prunable gitdir file points to non-existent location"
            )
            + record("worktree /gone/h", "HEAD \(Self.sha1)", "detached", "prunable")
        let worktrees = try parse(output)
        #expect(worktrees[1].isPrunable)
        #expect(worktrees[1].prunableReason == "gitdir file points to non-existent location")
        #expect(worktrees[2].isPrunable)
        #expect(worktrees[2].prunableReason == nil)
    }

    @Test func pathsWithSpacesUnicodeAndNewline() throws {
        let path = "/p/my app/ü 文件\nline two"
        let worktrees = try parse(record("worktree \(path)", "HEAD \(Self.sha1)", "branch refs/heads/ü branch"))
        #expect(worktrees[0].path.path == path)
        #expect(worktrees[0].branch == "ü branch")
    }

    @Test func sha256AndNullIds() throws {
        let output = record("worktree /p/app", "HEAD \(Self.sha256)", "branch refs/heads/main")
            + record("worktree /p/unborn", "HEAD \(String(repeating: "0", count: 40))", "branch refs/heads/new")
        let worktrees = try parse(output)
        #expect(worktrees[0].head?.hex == Self.sha256)
        #expect(worktrees[1].head == nil)
        #expect(worktrees[1].branch == "new")
    }

    @Test func unknownLabelsAreIgnored() throws {
        let output = record("worktree /p/app", "HEAD \(Self.sha1)", "branch refs/heads/main", "future value", "flag")
        #expect(try parse(output)[0].branch == "main")
    }

    @Test func emptyInputHasNoWorktrees() throws {
        #expect(try parse("").isEmpty)
    }

    static let malformed: [String] = [
        "worktree /p/app\0HEAD \(sha1)\0",
        "worktree /p/app\0HEAD \(sha1)",
        "worktree /p/app\0HEAD 0123\0\0",
        "worktree /p/app\0HEAD \(sha1.uppercased())\0\0",
        "HEAD \(sha1)\0worktree /p/app\0\0",
        "worktree /p/app\0\0",
        "worktree\0HEAD \(sha1)\0\0",
        "worktree /p/app\0HEAD \(sha1)\0worktree /p/b\0\0",
        "worktree /p/app\0HEAD \(sha1)\0branch main\0\0",
        "\0\0",
        "\0",
    ]

    @Test(arguments: malformed)
    func malformedOutputFails(_ text: String) {
        expectParseFailed(text.debugDescription) {
            _ = try parse(text)
        }
    }

    @Test func invalidUTF8Fails() {
        var bytes = Array("worktree /p/".utf8) + [0xFF] + [0]
        bytes += Array("HEAD \(Self.sha1)".utf8) + [0, 0]
        expectParseFailed("invalid UTF-8") {
            _ = try GitWorktreeListParser().parse(Data(bytes))
        }
    }
}
