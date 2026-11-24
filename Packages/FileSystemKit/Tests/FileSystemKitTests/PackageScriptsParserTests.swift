import CoreKit
@testable import FileSystemKit
import Foundation
import Testing

struct PackageScriptsParserTests {
    private static let path = "package.json"

    private func tasks(_ json: String, manager: PackageManager = .npm) throws -> [ProjectTask] {
        try PackageScriptsParser.tasks(in: Data(json.utf8), manager: manager, sourcePath: Self.path).tasks
    }

    @Test func scriptsKeepFileOrder() throws {
        let json = """
        {"name": "sample-app", "scripts": {"zeta": "z", "alpha": "a", "build:prod": "b", "mid": "m"}}
        """
        #expect(try tasks(json).map(\.name) == ["zeta", "alpha", "build:prod", "mid"])
    }

    @Test func commandLinesUseTheManagerAndQuoteNames() throws {
        let json = #"{"scripts": {"dev": "x", "with space": "y", "say\"hi": "z", "dựng": "w"}}"#
        let lines = try tasks(json, manager: .pnpm).map(\.commandLine)
        #expect(lines == ["pnpm run dev", "pnpm run 'with space'", "pnpm run 'say\"hi'", "pnpm run 'dựng'"])
        #expect(try tasks(json, manager: .pnpm).allSatisfy { $0.kind == .packageScript(.pnpm) && $0.folder.isEmpty })
    }

    @Test func nonStringValuesAreSkipped() throws {
        let json = #"{"scripts": {"a": "x", "b": 1, "c": null, "d": {"inner": "f"}, "e": ["g"], "h": true, "i": "y"}}"#
        #expect(try tasks(json).map(\.name) == ["a", "i"])
    }

    @Test func scriptsElsewhereInTheFileAreIgnored() throws {
        let json = """
        {"config": {"scripts": {"nested": "no"}}, "list": ["scripts", {"scripts": 1}],
         "description": "scripts", "scripts": {"real": "yes"}, "after": {"k": "scripts"}}
        """
        #expect(try tasks(json).map(\.name) == ["real"])
    }

    @Test func escapedKeysDecodeAndBackslashNamesAreSkipped() throws {
        let json = #"{"scripts": {"café": "x", "back\\slash": "y", "ok": "z"}}"#
        let result = try PackageScriptsParser.tasks(in: Data(json.utf8), manager: .npm, sourcePath: Self.path)
        #expect(result.tasks.map(\.name) == ["café", "ok"])
        #expect(result.skippedNames == 1)
    }

    @Test func duplicatedKeyIsListedOnceAtItsFirstPlace() throws {
        #expect(try tasks(#"{"scripts": {"a": "1", "b": "2", "a": "3"}}"#).map(\.name) == ["a", "b"])
    }

    @Test func missingOrEmptyScriptsGiveNoTasks() throws {
        #expect(try tasks(#"{"name": "sample"}"#).isEmpty)
        #expect(try tasks(#"{"scripts": {}}"#).isEmpty)
    }

    @Test(arguments: ["{not json", "[1, 2]", "\"text\"", #"{"scripts": "build"}"#, #"{"scripts": ["a"]}"#, ""])
    func invalidJSONOrScriptsThrows(json: String) {
        #expect(throws: ProjectTaskError.invalidPackageJSON(path: Self.path)) {
            try tasks(json)
        }
    }

    @Test func managerComesFromTheLockfile() {
        #expect(PackageScriptsParser.manager(forFileNames: ["package.json"]) == .npm)
        #expect(PackageScriptsParser.manager(forFileNames: ["package-lock.json"]) == .npm)
        #expect(PackageScriptsParser.manager(forFileNames: ["pnpm-lock.yaml"]) == .pnpm)
        #expect(PackageScriptsParser.manager(forFileNames: ["yarn.lock"]) == .yarn)
        #expect(PackageScriptsParser.manager(forFileNames: ["bun.lock"]) == .bun)
        #expect(PackageScriptsParser.manager(forFileNames: ["bun.lockb"]) == .bun)
    }

    @Test func severalLockfilesFollowThePriorityOrder() {
        #expect(PackageScriptsParser.manager(forFileNames: ["yarn.lock", "pnpm-lock.yaml", "bun.lock"]) == .pnpm)
        #expect(PackageScriptsParser.manager(forFileNames: ["bun.lockb", "yarn.lock"]) == .yarn)
        #expect(PackageScriptsParser.manager(forFileNames: ["bun.lockb", "package-lock.json"]) == .bun)
    }
}
