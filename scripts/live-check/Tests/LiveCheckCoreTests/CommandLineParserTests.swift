import Foundation
import LiveCheckCore
import Testing

struct CommandLineParserTests {
    let parser = CommandLineParser(catalog: CheckCatalog())

    @Test func parsesRunWithEveryOption() throws {
        let command = try parser.parse([
            "run", "--app", "/a/Kite.app", "--lock-owner", "LC1", "--checks", "A, C,42.7", "--evidence", "/e",
            "--appearance", "dark", "--root", "/r",
        ])
        #expect(command == ParsedCommand(
            subcommand: .run, app: "/a/Kite.app", root: "/r", lockOwner: "LC1", checks: ["A", "C", "42.7"],
            evidence: "/e", appearance: .dark
        ))
    }

    @Test func helpAnywhere() throws {
        #expect(try parser.parse(["--help"]).subcommand == .help)
        #expect(try parser.parse(["run", "--help"]).subcommand == .help)
        #expect(try parser.parse(["help"]).subcommand == .help)
    }

    @Test func usageErrors() {
        #expect(throws: UsageError.missingSubcommand) { try parser.parse([]) }
        #expect(throws: UsageError.unknownSubcommand("launch")) { try parser.parse(["launch"]) }
        #expect(throws: UsageError.missingOption("--app", .prepare)) { try parser.parse(["prepare"]) }
        #expect(throws: UsageError.missingOption("--lock-owner", .run)) { try parser.parse(["run", "--app", "x"]) }
        #expect(throws: UsageError.unknownOption("--app", .cleanup)) { try parser.parse(["cleanup", "--app", "x"]) }
        #expect(throws: UsageError.missingValue("--app")) { try parser.parse(["prepare", "--app"]) }
        #expect(throws: UsageError.missingValue("--app")) { try parser.parse(["prepare", "--app", "--root", "r"]) }
        #expect(throws: UsageError.repeatedOption("--app")) {
            try parser.parse(["prepare", "--app", "a", "--app", "b"])
        }
        #expect(throws: UsageError.unknownChecks(["AA"])) {
            try parser.parse(["run", "--app", "a", "--lock-owner", "o", "--checks", "A,AA"])
        }
        #expect(throws: UsageError.emptyChecks) {
            try parser.parse(["run", "--app", "a", "--lock-owner", "o", "--checks", ","])
        }
        #expect(throws: UsageError.badAppearance("blue")) {
            try parser.parse(["run", "--app", "a", "--lock-owner", "o", "--appearance", "blue"])
        }
    }

    @Test func guardSelftestTakesNoOptions() throws {
        #expect(try parser.parse(["guard-selftest"]) == ParsedCommand(subcommand: .guardSelftest))
        #expect(throws: UsageError.self) { try parser.parse(["guard-selftest", "--root", "/r"]) }
    }

    @Test func helpTextNamesEverySubcommand() {
        for subcommand in Subcommand.allCases where subcommand != .help {
            #expect(HelpText.usage.contains("kite-live-check \(subcommand.rawValue)"))
        }
    }
}

struct SmallPartsTests {
    @Test func appearanceArguments() {
        #expect(Appearance.light.launchArguments.isEmpty)
        #expect(Appearance.dark.launchArguments == ["-AppleInterfaceStyle", "Dark"])
    }

    @Test func locatorSearchesThePathInOrder() {
        let locator = ExecutableLocator(searchPath: "/a::/b:/c") { $0 == "/b/git" || $0 == "/c/git" }
        #expect(locator.locate("git")?.path == "/b/git")
        #expect(locator.locate("codesign") == nil)
        #expect(ExecutableLocator(searchPath: "") { _ in true }.locate("git") == nil)
    }

    @Test func screenshotNames() {
        #expect(EvidenceNaming.screenshotName(checkID: "A", index: 1) == "A.png")
        #expect(EvidenceNaming.screenshotName(checkID: "A", index: 2) == "A-2.png")
        #expect(EvidenceNaming.screenshotName(checkID: "42.7", index: 3) == "42.7-3.png")
        #expect(EvidenceNaming.screenshotName(checkID: "a/b", index: 1) == "a_b.png")
    }

    @Test func folderStamp() throws {
        let utc = try #require(TimeZone(identifier: "UTC"))
        let date = Date(timeIntervalSince1970: 1_794_412_800) // 2026-11-11 16:00 UTC
        #expect(EvidenceNaming.folderName(for: date, timeZone: utc) == "20261111-1600")
    }

    /// AXPROBE: a second run in the same minute gets a folder of its own instead of writing over the first one's.
    @Test func folderStampIsUniqueWithinOneMinute() throws {
        let utc = try #require(TimeZone(identifier: "UTC"))
        let date = Date(timeIntervalSince1970: 1_794_412_800) // 2026-11-11 16:00 UTC
        func name(taken: Set<String>) -> String {
            EvidenceNaming.uniqueFolderName(for: date, timeZone: utc) { taken.contains($0) }
        }
        #expect(name(taken: []) == "20261111-1600")
        #expect(name(taken: ["20261111-1559"]) == "20261111-1600")
        #expect(name(taken: ["20261111-1600"]) == "20261111-1600-2")
        #expect(name(taken: ["20261111-1600", "20261111-1600-2", "20261111-1600-3"]) == "20261111-1600-4")
        #expect(name(taken: ["20261111-1600", "20261111-1600-3"]) == "20261111-1600-2")
    }

    @Test func lockOwner() {
        #expect(LockOwnerCheck.check(ownerFileContents: "LC1-run\n", requestedOwner: "LC1-run") == .held)
        #expect(LockOwnerCheck.check(ownerFileContents: nil, requestedOwner: "LC1-run") == .noLock)
        #expect(LockOwnerCheck.check(ownerFileContents: "other", requestedOwner: "LC1-run") == .ownedByOther("other"))
        #expect(LockOwnerCheck.check(ownerFileContents: "", requestedOwner: " ") == .emptyOwner)
    }

    @Test func keyStrokeDescription() {
        #expect(KeyStroke(.t, [.command, .shift]).description == "⇧⌘t")
        #expect(KeyModifiers([.control, .option, .shift, .command]).symbols == "⌃⌥⇧⌘")
        #expect(KeyCode.returnKey.rawValue == 0x24)
        #expect(Set(KeyCode.allCases.map(\.rawValue)).count == KeyCode.allCases.count)
    }
}
