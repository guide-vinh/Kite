import CoreKit
import Foundation
@testable import GitKit
import Testing

/// `GitFilterConfig`: which drivers are the repository's, which index entries are submodules, and the environment.
struct GitFilterConfigTests {
    private static func bytes(_ fields: [String]) -> [UInt8] {
        Array(fields.map { $0 + "\u{0}" }.joined().utf8)
    }

    @Test func repositoryScopedDriversAreUntrustedAndUserScopedOnesTrusted() throws {
        let output = Self.bytes([
            "local", "filter.evil.clean", "worktree", "filter.wt.process", "global", "filter.lfs.clean",
            "system", "filter.sys.smudge", "command", "filter.cmd.clean", "local", "filter.evil.required",
            "local", "filter.a.b=c.clean", "global", "filter.both.clean", "local", "filter.both.smudge",
        ])
        #expect(try GitFilterConfig.untrustedFilterNames(output) == ["evil", "wt", "a.b=c", "both"])
    }

    @Test func noOutputMeansNoDrivers() throws {
        #expect(try GitFilterConfig.untrustedFilterNames([]).isEmpty)
    }

    @Test func unpairedOrNonUTF8OutputIsRefused() {
        #expect(throws: GitError.self) { try GitFilterConfig.untrustedFilterNames(Self.bytes(["local"])) }
        let invalid: [UInt8] = Array("local\u{0}filter.".utf8) + [0xFF] + Array(".clean\u{0}".utf8)
        #expect(throws: GitError.self) { try GitFilterConfig.untrustedFilterNames(invalid) }
    }

    @Test(arguments: [
        ("filter.x.clean", "x"), ("filter.a.b.c.process", "a.b.c"), ("filter.clean", nil), ("diff.x.textconv", nil),
    ] as [(String, String?)])
    func filterNameIsTheSubsection(key: String, name: String?) {
        #expect(GitFilterConfig.filterName(key) == name)
    }

    @Test func gitlinksAreTheMode160000Entries() throws {
        let oid = String(repeating: "a", count: 40)
        let output = Self.bytes([
            "100644 \(oid) 0\tREADME.md", "160000 \(oid) 0\tlib/sub module", "120000 \(oid) 0\tlink",
            "160000 \(oid) 0\tvendor\tx",
        ])
        #expect(try GitFilterConfig.gitlinkPaths(output) == [
            GitRepositoryPath("lib/sub module"), GitRepositoryPath("vendor\tx"),
        ])
    }

    @Test func environmentNumbersAfterTheInheritedEntries() {
        let variables = GitFilterConfig.neutralizingEnvironment(["a=b"], inheritedCount: 2)
        #expect(variables == [
            "GIT_CONFIG_COUNT": "6",
            "GIT_CONFIG_KEY_2": "filter.a=b.clean", "GIT_CONFIG_VALUE_2": "",
            "GIT_CONFIG_KEY_3": "filter.a=b.smudge", "GIT_CONFIG_VALUE_3": "",
            "GIT_CONFIG_KEY_4": "filter.a=b.process", "GIT_CONFIG_VALUE_4": "",
            "GIT_CONFIG_KEY_5": "filter.a=b.required", "GIT_CONFIG_VALUE_5": "false",
        ])
        #expect(GitFilterConfig.neutralizingEnvironment([], inheritedCount: 0).isEmpty)
    }
}
