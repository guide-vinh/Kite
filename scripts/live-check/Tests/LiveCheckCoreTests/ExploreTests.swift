import Foundation
import LiveCheckCore
import Testing

struct ExploreParsingTests {
    let parser = CommandLineParser(catalog: CheckCatalog())

    @Test func parsesExploreWithRepeatedOptions() throws {
        let command = try parser.parse([
            "explore", "--app", "/a/Kite.app", "--owner", "LC1-p2", "--open", "in-sync", "--open", "open-later/one/",
            "--default", "terminalFontSize=int:14", "--default", "showHidden=true", "--out", "/o/dump.txt",
        ])
        #expect(command == ParsedCommand(
            subcommand: .explore, app: "/a/Kite.app", owner: "LC1-p2", opens: ["in-sync", "open-later/one"],
            defaults: [
                DefaultsEntry(key: "terminalFontSize", value: .int(14)),
                DefaultsEntry(key: "showHidden", value: .bool(true)),
            ],
            out: "/o/dump.txt"
        ))
    }

    @Test func exploreNeedsAppAndOwner() {
        #expect(throws: UsageError.missingOption("--owner", .explore)) { try parser.parse(["explore", "--app", "a"]) }
        #expect(throws: UsageError.missingOption("--app", .explore)) { try parser.parse(["explore", "--owner", "o"]) }
    }

    @Test func onlyExploreRepeatsOpenAndDefault() {
        #expect(throws: UsageError.repeatedOption("--app")) {
            try parser.parse(["explore", "--app", "a", "--app", "b", "--owner", "o"])
        }
        #expect(throws: UsageError.unknownOption("--open", .run)) {
            try parser.parse(["run", "--app", "a", "--lock-owner", "o", "--open", "in-sync"])
        }
        #expect(throws: UsageError.unknownOption("--lock-owner", .explore)) {
            try parser.parse(["explore", "--app", "a", "--owner", "o", "--lock-owner", "x"])
        }
    }

    @Test(arguments: ["/etc", "~/x", "../outside", "in-sync/../../x", "a//b", "./in-sync", ""])
    func badOpenPathsAreRefused(path: String) {
        #expect(throws: UsageError.badOpenPath(path)) {
            try parser.parse(["explore", "--app", "a", "--owner", "o", "--open", path])
        }
    }

    @Test func exploreDumpName() throws {
        let utc = try #require(TimeZone(identifier: "UTC"))
        let date = Date(timeIntervalSince1970: 1_794_412_805) // 2026-11-11 16:00:05 UTC
        #expect(EvidenceNaming.exploreFileName(for: date, timeZone: utc) == "explore-20261111-160005.txt")
    }

    @Test func exploreLockLivesInTheAgentFolder() {
        let paths = AgentPaths(
            root: URL(fileURLWithPath: "/r"), identity: CopyIdentity(),
            agentBase: URL(fileURLWithPath: "/r/build/live-check")
        )
        #expect(paths.exploreLock.path == "/r/build/live-check/agent/explore.lock")
        #expect(paths.exploreLockOwner.path == "/r/build/live-check/agent/explore.lock/owner")
        #expect(paths.isInsideAgentFolder(paths.exploreLock))
    }
}

struct DefaultsEntryTests {
    @Test func typePrefixes() throws {
        #expect(try DefaultsValue.parse("bool:yes") == .bool(true))
        #expect(try DefaultsValue.parse("bool:0") == .bool(false))
        #expect(try DefaultsValue.parse("int:-3") == .int(-3))
        #expect(try DefaultsValue.parse("string:42") == .string("42"))
        #expect(try DefaultsValue.parse("string:") == .string(""))
    }

    @Test func inference() throws {
        #expect(try DefaultsValue.parse("true") == .bool(true))
        #expect(try DefaultsValue.parse("false") == .bool(false))
        #expect(try DefaultsValue.parse("12") == .int(12))
        #expect(try DefaultsValue.parse("yes") == .string("yes"))
        #expect(try DefaultsValue.parse("Menlo Regular") == .string("Menlo Regular"))
    }

    @Test func badValuesAreRefused() {
        #expect(throws: UsageError.self) { try DefaultsValue.parse("bool:maybe") }
        #expect(throws: UsageError.self) { try DefaultsValue.parse("int:1.5") }
    }

    @Test func entries() throws {
        #expect(try DefaultsEntry.parse("a=b=c") == DefaultsEntry(key: "a", value: .string("b=c")))
        #expect(try DefaultsEntry.parse("k=") == DefaultsEntry(key: "k", value: .string("")))
        for bad in ["novalue", "=x", "-k=1", "two words=1"] {
            #expect(throws: UsageError.self) { try DefaultsEntry.parse(bad) }
        }
    }

    @Test func writeArgumentsUseTheGivenDomainAndType() {
        let domain = CopyIdentity().bundleID
        #expect(DefaultsEntry(key: "k", value: .bool(false)).writeArguments(domain: domain)
            == ["write", "com.kite.app.agentcheck", "k", "-bool", "false"])
        #expect(DefaultsEntry(key: "n", value: .int(3)).writeArguments(domain: domain)
            == ["write", "com.kite.app.agentcheck", "n", "-int", "3"])
        #expect(DefaultsEntry(key: "s", value: .string("-x")).writeArguments(domain: domain)
            == ["write", "com.kite.app.agentcheck", "s", "-string", "-x"])
    }
}

struct FixturePathPolicyTests {
    let paths = AgentPaths(
        root: URL(fileURLWithPath: "/r"), identity: CopyIdentity(),
        agentBase: URL(fileURLWithPath: "/r/build/live-check")
    )

    @Test func onlyStrictDescendantsOfTheFixturesFolder() throws {
        #expect(FixturePathPolicy.isFixture(paths.fixtures.appendingPathComponent("in-sync"), paths: paths))
        #expect(FixturePathPolicy.isFixture(
            paths.fixtures.appendingPathComponent("editor-sample/README.md"),
            paths: paths
        ))
        #expect(!FixturePathPolicy.isFixture(paths.fixtures, paths: paths))
        #expect(!FixturePathPolicy.isFixture(
            paths.fixtures.appendingPathComponent("../KiteAgentCheck.app"),
            paths: paths
        ))
        #expect(!FixturePathPolicy.isFixture(URL(fileURLWithPath: "/r/build/live-check/repos/x"), paths: paths))
        #expect(!FixturePathPolicy.isFixture(URL(fileURLWithPath: "/elsewhere/in-sync"), paths: paths))
        #expect(try !FixturePathPolicy.isFixture(#require(URL(string: "https://example.com/in-sync")), paths: paths))
    }

    @Test func relativePaths() throws {
        #expect(try FixturePathPolicy.relativePath("in-sync") == "in-sync")
        #expect(try FixturePathPolicy.relativePath("open-later/two/") == "open-later/two")
    }
}

struct MenuShortcutTests {
    @Test func modifiersAndCharacters() {
        #expect(MenuShortcut.text(character: "T", modifiers: 0, glyph: nil) == "⌘T")
        #expect(MenuShortcut.text(character: "T", modifiers: 1, glyph: nil) == "⇧⌘T")
        #expect(MenuShortcut.text(character: "F", modifiers: 1 | 2 | 4, glyph: nil) == "⌃⌥⇧⌘F")
        #expect(MenuShortcut.text(character: "`", modifiers: 4 | 8, glyph: nil) == "⌃`")
        #expect(MenuShortcut.text(character: ",", modifiers: nil, glyph: nil) == "⌘,")
    }

    /// Seen in the first explore dump: Move to Trash (⌘⌫) and Move Line Up (⌥⇧↑) printed no key.
    @Test func unprintableCharactersAreNamed() {
        #expect(MenuShortcut.text(character: "\u{8}", modifiers: 0, glyph: nil) == "⌘⌫")
        #expect(MenuShortcut.text(character: "\u{F700}", modifiers: 1 | 2 | 8, glyph: nil) == "⌥⇧↑")
        #expect(MenuShortcut.text(character: "\u{F704}", modifiers: 0, glyph: 0x6F) == "⌘glyph 111")
        #expect(MenuShortcut.text(character: "\u{F704}", modifiers: 0, glyph: nil) == "⌘U+F704")
    }

    @Test func glyphsAndNoShortcut() {
        #expect(MenuShortcut.text(character: "", modifiers: 0, glyph: 0x0B) == "⌘↩")
        #expect(MenuShortcut.text(character: nil, modifiers: 2, glyph: 0x64) == "⌥⌘←")
        #expect(MenuShortcut.text(character: nil, modifiers: 0, glyph: 0x99) == "⌘glyph 153")
        #expect(MenuShortcut.text(character: nil, modifiers: 0, glyph: 0) == nil)
        #expect(MenuShortcut.text(character: "", modifiers: nil, glyph: nil) == nil)
    }
}

struct ExploreFocusCheckTests {
    let copy = CopyIdentity().bundleID

    func problem(
        before: String? = "com.example.editor", now: String? = "com.example.editor", active: Bool = false,
        hidden: Bool = true, onScreen: Int = 0
    ) -> String? {
        ExploreFocusCheck.problem(
            frontmostBefore: before, frontmostNow: now, copyIsActive: active, copyIsHidden: hidden,
            copyOnScreenWindows: onScreen, copyBundleID: copy
        )
    }

    @Test func untouchedFocusIsFine() {
        #expect(problem() == nil)
        #expect(problem(before: nil, now: nil) == nil)
    }

    @Test func everyFocusOrVisibilityChangeIsAProblem() {
        #expect(problem(active: true) != nil)
        #expect(problem(now: copy) != nil)
        #expect(problem(now: "com.example.other") != nil)
        #expect(problem(hidden: false) != nil)
        #expect(problem(onScreen: 1) != nil)
        #expect(ExploreFocusCheck.stopAdvice == "explore: the copy took focus; do not run explore again")
    }
}
