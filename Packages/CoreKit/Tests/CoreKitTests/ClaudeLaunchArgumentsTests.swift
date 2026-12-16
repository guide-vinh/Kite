@testable import CoreKit
import Foundation
import Testing

/// RCRESUME: `--remote-control [name]` and `--add-dir <directories...>` read from a Claude Code process's arguments as
/// Claude Code's own parser reads them; nothing else is kept.
struct ClaudeLaunchArgumentsTests {
    private static let folder = URL(filePath: "/Volumes/Invented/Dự án", directoryHint: .isDirectory)

    private static func options(_ words: [String]) -> AgentLaunchOptions {
        ClaudeLaunchArguments.options(in: ["claude"] + words, workingDirectory: folder)
    }

    private static func paths(_ options: AgentLaunchOptions) -> [String] {
        options.additionalDirectories.map { ClaudeLaunchLine.path(of: $0) }
    }

    @Test func aPlainSessionHasNone() {
        #expect(Self.options([]) == .none)
        #expect(Self.options(["--resume", "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10"]) == .none)
    }

    @Test func remoteControlWithoutAName() {
        let options = Self.options(["--remote-control", "--add-dir", "/tmp/a"])
        #expect(options.remoteControl)
        #expect(options.remoteControlName == nil)
        #expect(Self.paths(options) == ["/tmp/a"])
    }

    @Test func remoteControlTakesTheNextWordAsItsName() {
        let options = Self.options(["--remote-control", "Hako hub", "--name", "x"])
        #expect(options.remoteControl)
        #expect(options.remoteControlName == "Hako hub")
        #expect(Self.options(["--remote-control=hub"]).remoteControlName == "hub")
        #expect(Self.options(["--remote-control="]) == AgentLaunchOptions(remoteControl: true))
    }

    @Test func remoteControlAsTheLastWord() {
        let options = Self.options(["--settings", "/tmp/s.json", "--remote-control"])
        #expect(options == AgentLaunchOptions(remoteControl: true))
    }

    @Test func addDirTakesEveryFolderUpToTheNextOption() {
        let options = Self.options([
            "--add-dir", "/tmp/one", "/tmp/Dự án 2", "--add-dir=/tmp/three", "--add-dir", "/tmp/four",
        ])
        #expect(Self.paths(options) == ["/tmp/one", "/tmp/Dự án 2", "/tmp/three", "/tmp/four"])
        #expect(!options.remoteControl)
    }

    @Test func aRelativeFolderIsReadAgainstTheTabsFolder() {
        let paths = Self.paths(Self.options(["--add-dir", "sub", "../up"]))
        #expect(paths == ["/Volumes/Invented/Dự án/sub", "/Volumes/Invented/up"])
        let none = ClaudeLaunchArguments.options(in: ["claude", "--add-dir", "sub"], workingDirectory: nil)
        #expect(none == .none)
    }

    @Test func duplicatesAndEmptyValuesAreDropped() {
        #expect(Self.paths(Self.options(["--add-dir", "/tmp/a", "/tmp/a/", "", "--add-dir="])) == ["/tmp/a"])
    }

    @Test func optionsAfterTheEndOfOptionsAreNotRead() {
        #expect(Self.options(["--", "--remote-control", "--add-dir", "/tmp/a"]) == .none)
    }

    @Test func theProgramItselfIsNotRead() {
        let options = ClaudeLaunchArguments.options(in: ["--remote-control", "hub"], workingDirectory: nil)
        #expect(options == .none)
    }

    @Test func aNameWithoutRemoteControlIsDropped() {
        #expect(AgentLaunchOptions(remoteControl: false, remoteControlName: "hub").remoteControlName == nil)
    }
}
