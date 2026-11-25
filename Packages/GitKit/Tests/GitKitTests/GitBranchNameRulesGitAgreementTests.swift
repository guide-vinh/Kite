import CoreKit
import Foundation
import GitKit
import Testing

/// `GitBranchNameRules.formatIssues(for:)` agrees with the real `git check-ref-format --branch` on every fixture name.
/// Git runs in a sandbox folder that is not a repository, so `@{-1}` style names are checked, not expanded.
struct GitBranchNameRulesGitAgreementTests {
    static let names: [String] = [
        "main", "feature/new-ui", "ai-session-12", "ü", "u\u{0308}", "日本/ブランチ", "emoji-🚀", "Ünïcödé/ẞ",
        "a.b", "a./b", "x.lockx", "a/b.lockx", "a-", "a_b", "a+b", "a=b", "a,b", "a;b", "a'b", "a\"b", "a!b",
        "a#b", "a$b", "a%b", "a&b", "a(b)", "a{b}", "a]b", "a|b", "a<b>", "a@b", "@/x", "x/@", "@", "x/HEAD",
        "head", "HEAD", "-x", "x/-y", "", ".", "..", ".a", "a/.b", "a..b", "a/../b", "a.lock", "a.lock/b",
        "a/b.lock", ".lock", "a.", "a/b.", "/a", "a/", "a//b", "a b", "a~b", "a^b", "a:b", "a?b", "a*b", "a[b",
        "a\\b", "a\tb", "a\nb", "a\u{7F}b", "a\u{01}b", "a@{b", "@{-1}", "@{", "a@", "{a}", "a/b/c/d/e",
    ]

    @Test func rulesMatchGit() async throws {
        let sandbox = try GitTestSandbox()
        defer { sandbox.remove() }
        let folder = try sandbox.makeDirectory("not-a-repository")
        for name in Self.names {
            let result = try await sandbox.gitResult(["check-ref-format", "--branch", name], in: folder)
            let printed = String(decoding: result.standardOutput, as: UTF8.self)
            // Git may print the name decomposed (NFD): `String` equality is canonical equivalence.
            let gitAccepts = result.status == .exited(0) && printed == name + "\n"
            let rules = GitBranchNameRules.formatIssues(for: name)
            #expect(rules.isEmpty == gitAccepts, "\(name.debugDescription): git \(gitAccepts), rules \(rules)")
        }
    }
}
