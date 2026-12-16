@testable import CoreKit
import Foundation
import Testing

/// RCRESUME: a Claude Code session resumed by id gets back `--remote-control [name]` and its `--add-dir` folders, each
/// value quoted; the picker and Codex never do.
struct AgentResumeLaunchLineTests {
    private static let id = "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10"
    private static let plain = "claude --resume \(id)"

    private static func folder(_ path: String) -> URL {
        URL(filePath: path, directoryHint: .isDirectory)
    }

    private static func line(_ launch: AgentLaunchOptions, kind: AgentToolKind = .claude) -> String {
        AgentResumeLine.line(for: kind, sessionID: id, launch: launch)
    }

    @Test func withoutRemoteControlTheLineIsUnchanged() {
        #expect(Self.line(.none) == Self.plain)
        #expect(AgentResumeLine.line(for: .claude, sessionID: Self.id) == Self.plain)
    }

    @Test func remoteControlWithoutAName() {
        #expect(Self.line(AgentLaunchOptions(remoteControl: true)) == Self.plain + " --remote-control")
    }

    @Test func remoteControlWithAName() {
        #expect(Self.line(AgentLaunchOptions(remoteControl: true, remoteControlName: "Hako")) == Self.plain
            + " --remote-control Hako")
        #expect(Self.line(AgentLaunchOptions(remoteControl: true, remoteControlName: "Dự án hub")) == Self.plain
            + " --remote-control 'Dự án hub'")
    }

    @Test func everyAddedFolderComesBackQuoted() {
        let launch = AgentLaunchOptions(
            remoteControl: true, remoteControlName: "hub",
            additionalDirectories: [Self.folder("/tmp/one"), Self.folder("/tmp/Dự án"), Self.folder("/tmp/it's")]
        )
        #expect(Self.line(launch) == Self.plain
            + #" --remote-control hub --add-dir /tmp/one --add-dir '/tmp/Dự án' --add-dir '/tmp/it'\''s'"#)
    }

    @Test func aHostileNameIsQuotedOrLeftOut() {
        let quoted = AgentLaunchOptions(remoteControl: true, remoteControlName: "$(rm -rf ~); `id`")
        #expect(Self.line(quoted) == Self.plain + " --remote-control '$(rm -rf ~); `id`'")
        for name in ["a\nb", "a\\b", "--dangerously-skip-permissions", "-x"] {
            let launch = AgentLaunchOptions(remoteControl: true, remoteControlName: name)
            #expect(Self.line(launch) == Self.plain + " --remote-control")
        }
    }

    @Test func aHostileFolderIsQuotedOrLeftOut() {
        let launch = AgentLaunchOptions(additionalDirectories: [
            Self.folder("/tmp/$(id) `x`;"), Self.folder("/tmp/new\nline"), Self.folder("/tmp/back\\slash"),
        ])
        #expect(Self.line(launch) == Self.plain + " --add-dir '/tmp/$(id) `x`;'")
    }

    @Test func aMissingFolderIsDropped() {
        let launch = AgentLaunchOptions(
            remoteControl: true, additionalDirectories: [Self.folder("/tmp/kept"), Self.folder("/tmp/gone")]
        )
        let kept = launch.keepingDirectories { $0.lastPathComponent != "gone" }
        #expect(kept.remoteControl)
        #expect(Self.line(kept) == Self.plain + " --remote-control --add-dir /tmp/kept")
    }

    @Test func thePickerAndCodexNeverCarryThem() {
        let launch = AgentLaunchOptions(remoteControl: true, additionalDirectories: [Self.folder("/tmp/one")])
        #expect(AgentResumeLine.line(for: .claude, sessionID: nil, launch: launch) == "claude --resume")
        #expect(AgentResumeLine.line(for: .claude, sessionID: "nope", launch: launch) == "claude --resume")
        #expect(Self.line(launch, kind: .codex) == "codex resume \(Self.id)")
    }

    @Test func theLineReadsBackToTheSameOptions() {
        let launch = AgentLaunchOptions(
            remoteControl: true, remoteControlName: "hub", additionalDirectories: [Self.folder("/tmp/one")]
        )
        let words = Self.line(launch).split(separator: " ").map(String.init)
        #expect(ClaudeLaunchArguments.options(in: words, workingDirectory: nil) == launch)
    }
}
