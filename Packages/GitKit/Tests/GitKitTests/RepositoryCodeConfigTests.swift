import CoreKit
@testable import GitKit
import Testing

/// `RepositoryCodeConfig.parse` on fixture `git config --show-scope -z --get-regexp` output.
struct RepositoryCodeConfigTests {
    private func output(_ entries: [(scope: String, key: String, value: String?)]) -> [UInt8] {
        var bytes: [UInt8] = []
        for entry in entries {
            bytes += Array(entry.scope.utf8)
            bytes.append(0)
            bytes += Array(entry.key.utf8)
            if let value = entry.value {
                bytes.append(0x0A)
                bytes += Array(value.utf8)
            }
            bytes.append(0)
        }
        return bytes
    }

    @Test func emptyOutputIsNothing() throws {
        #expect(try RepositoryCodeConfig.parse([]) == .init(commands: [], hooks: .standard))
    }

    @Test func kitesOwnCommandLineHooksPathIsIgnored() throws {
        let parsed = try RepositoryCodeConfig.parse(output([("command", "core.hookspath", "/dev/null")]))
        #expect(parsed.hooks == .standard)
    }

    @Test func theLastHooksPathWins() throws {
        let local = try RepositoryCodeConfig.parse(output([
            ("global", "core.hookspath", "~/hooks"), ("local", "core.hookspath", ".husky"),
        ]))
        let worktree = try RepositoryCodeConfig.parse(output([
            ("local", "core.hookspath", ".husky"), ("system", "core.hookspath", "/etc/hooks"),
        ]))
        #expect(local.hooks == .repository(".husky"))
        #expect(worktree.hooks == .user)
    }

    @Test func repositoryCommandsAreListedOncePerKeyWithTheLastValue() throws {
        let parsed = try RepositoryCodeConfig.parse(output([
            ("global", "gpg.program", "user-gpg"),
            ("local", "gpg.program", "first"),
            ("local", "merge.x.driver", "merge-it"),
            ("worktree", "gpg.program", "second"),
            ("local", "filter.y.clean", ""),
            ("local", "diff.z.textconv", nil),
        ]))
        #expect(parsed.commands == [
            RepositoryCodeItem(kind: .command, name: "gpg.program", value: "second"),
            RepositoryCodeItem(kind: .command, name: "merge.x.driver", value: "merge-it"),
        ])
    }

    @Test func unpairedOutputFails() {
        #expect(throws: GitError.self) {
            try RepositoryCodeConfig.parse(Array("local".utf8) + [0])
        }
    }
}
