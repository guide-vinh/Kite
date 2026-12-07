@testable import CoreKit
import Foundation
import Testing

struct ClaudeLaunchLineTests {
    @Test func noNameIsPlainClaude() {
        #expect(ClaudeLaunchLine.line(name: nil) == "claude")
        #expect(ClaudeLaunchLine.line(name: "") == "claude")
    }

    @Test func aPlainName() {
        #expect(ClaudeLaunchLine.line(name: "Kite") == "claude --name Kite")
    }

    @Test func aNameWithSpacesQuotesAndExpansionsIsQuoted() {
        #expect(ClaudeLaunchLine.line(name: "My App") == "claude --name 'My App'")
        #expect(ClaudeLaunchLine.line(name: "Bob's $HOME `x`") == "claude --name 'Bob'\\''s $HOME `x`'")
    }

    @Test func aNameWithANewlineIsLeftOut() {
        #expect(ClaudeLaunchLine.line(name: "a\nb") == "claude")
    }

    @Test func foldersFollowAsAddDirWithoutTheTrailingSlash() {
        let folders = [
            URL(filePath: "/tmp/one", directoryHint: .isDirectory),
            URL(filePath: "/tmp/Dự án", directoryHint: .isDirectory),
        ]
        #expect(
            ClaudeLaunchLine.line(name: "agent-tong", additionalDirectories: folders)
                == "claude --name agent-tong --add-dir /tmp/one --add-dir '/tmp/Dự án'"
        )
    }

    @Test func aFolderWithAControlCharacterIsSkipped() {
        let folders = [URL(filePath: "/tmp/a\nb"), URL(filePath: "/tmp/ok")]
        #expect(ClaudeLaunchLine.line(name: nil, additionalDirectories: folders) == "claude --add-dir /tmp/ok")
    }

    @Test func theLinePassesTheCommandCheck() throws {
        let line = ClaudeLaunchLine.line(name: "x'y", additionalDirectories: [URL(filePath: "/tmp/a b")])
        let command = try AISessionCommand(settingsValue: line)
        #expect(command.line == line)
        #expect(command.toolNameToCheck == "claude")
    }

    @Test func theSettingsFileFollowsTheCommand() throws {
        let file = URL(filePath: "/Users/sam/Library/Application Support/kite/StatusLine/0a1b.json")
        let option = "--settings '/Users/sam/Library/Application Support/kite/StatusLine/0a1b.json'"
        let lines = ["claude": "claude \(option)", "claude --name 'My App'": "claude \(option) --name 'My App'",
                     "claude --resume": "claude \(option) --resume"]
        for (line, expected) in lines {
            let typed = ClaudeLaunchLine.adding(settingsFile: file, to: line)
            #expect(typed == expected)
            #expect(try AISessionCommand(settingsValue: typed).line == expected)
        }
    }

    @Test func aLineOrAPathThatCannotTakeItStaysAsItIs() {
        let file = URL(filePath: "/tmp/a.json")
        #expect(ClaudeLaunchLine.adding(settingsFile: file, to: "claudette") == "claudette")
        #expect(ClaudeLaunchLine.adding(settingsFile: file, to: "codex resume") == "codex resume")
        #expect(ClaudeLaunchLine.adding(settingsFile: URL(filePath: "/tmp/a\\b.json"), to: "claude") == "claude")
    }
}
