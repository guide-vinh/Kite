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
            "local", "filter.evil.clean\nsh -c x", "worktree", "filter.wt.process\ny", "global", "filter.lfs.clean\nz",
            "system", "filter.sys.smudge\nz", "command", "filter.cmd.clean\nz", "local", "filter.evil.required\ntrue",
            "local", "filter.a.b=c.clean\nz", "global", "filter.both.clean\nz", "local", "filter.both.smudge\nz",
            "local", "filter.novalue.clean",
        ])
        #expect(try GitFilterConfig.untrustedFilterNames(output) == ["evil", "wt", "a.b=c", "both", "novalue"])
    }

    /// `git lfs install --local` writes the standard driver into `.git/config`: kept, under any name. One changed value
    /// switches the whole driver off.
    @Test func standardRepositoryLFSIsKeptAndATamperedOneSwitchedOff() throws {
        let standard = [
            "local", "filter.lfs.clean\ngit-lfs clean -- %f", "local", "filter.lfs.smudge\ngit-lfs smudge -- %f",
            "local", "filter.lfs.process\ngit-lfs filter-process", "local", "filter.lfs.required\ntrue",
            "local", "filter.other.required\nfalse",
        ]
        #expect(try GitFilterConfig.untrustedFilterNames(Self.bytes(standard)).isEmpty)
        let tampered = standard + ["local", "filter.lfs.clean\nsh -c 'git-lfs clean -- %f; touch x'"]
        #expect(try GitFilterConfig.untrustedFilterNames(Self.bytes(tampered)) == ["lfs"])
        let extra = standard + ["local", "filter.lfs.smudge\ngit-lfs smudge -- %f "]
        #expect(try GitFilterConfig.untrustedFilterNames(Self.bytes(extra)) == ["lfs"])
        let unknownVariable = ["local", "filter.lfs.cleanup\ngit-lfs clean -- %f"]
        #expect(try GitFilterConfig.untrustedFilterNames(Self.bytes(unknownVariable)) == ["lfs"])
    }

    @Test func noOutputMeansNoDrivers() throws {
        #expect(try GitFilterConfig.untrustedFilterNames([]).isEmpty)
    }

    @Test func unpairedOrNonUTF8OutputIsRefused() {
        #expect(throws: GitError.self) { try GitFilterConfig.untrustedFilterNames(Self.bytes(["local"])) }
        let invalid: [UInt8] = Array("local\u{0}filter.".utf8) + [0xFF] + Array(".clean\nx\u{0}".utf8)
        #expect(throws: GitError.self) { try GitFilterConfig.untrustedFilterNames(invalid) }
    }

    @Test func aValueThatIsNotUTF8SwitchesTheDriverOff() throws {
        let output: [UInt8] = Array("local\u{0}filter.lfs.clean\n".utf8) + [0xFF] + [0]
        #expect(try GitFilterConfig.untrustedFilterNames(output) == ["lfs"])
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
