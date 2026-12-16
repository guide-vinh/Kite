@testable import CoreKit
import Foundation
import Testing

/// RCRESUME2: Remote Control turned on inside a session (its pid file names a bridge) joins what the arguments say;
/// the arguments' name wins, else the file's session name; the folders stay.
struct AgentLaunchOptionsSessionTests {
    private static let id = "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10"
    private static let folder = URL(filePath: "/Volumes/Invented/Dự án", directoryHint: .isDirectory)

    @Test func theFileTurnsRemoteControlOnWithItsName() {
        let options = AgentLaunchOptions.none.adding(AgentSessionRemoteControl(isOn: true, name: "Hako"))
        #expect(options == AgentLaunchOptions(remoteControl: true, remoteControlName: "Hako"))
        #expect(AgentResumeLine.line(for: .claude, sessionID: Self.id, launch: options)
            == "claude --resume \(Self.id) --remote-control Hako")
    }

    @Test func theArgumentsNameWinsAndTheFoldersStay() {
        let argv = AgentLaunchOptions(
            remoteControl: true, remoteControlName: "hub", additionalDirectories: [Self.folder]
        )
        #expect(argv.adding(AgentSessionRemoteControl(isOn: true, name: "Hako")) == argv)
        let unnamed = AgentLaunchOptions(remoteControl: true, additionalDirectories: [Self.folder])
        #expect(unnamed.adding(AgentSessionRemoteControl(isOn: true, name: "Hako")) == AgentLaunchOptions(
            remoteControl: true, remoteControlName: "Hako", additionalDirectories: [Self.folder]
        ))
    }

    @Test func aFileWithoutBridgeOrNoFileChangesNothing() {
        let argv = AgentLaunchOptions(remoteControl: true, remoteControlName: "hub")
        #expect(argv.adding(AgentSessionRemoteControl(isOn: false, name: "Hako")) == argv)
        #expect(argv.adding(nil) == argv)
        #expect(AgentLaunchOptions.none.adding(AgentSessionRemoteControl(isOn: false, name: "Hako")) == .none)
    }

    @Test func anEmptyOrHostileFileNameIsHandledLikeAnArgumentName() {
        let empty = AgentLaunchOptions.none.adding(AgentSessionRemoteControl(isOn: true, name: ""))
        #expect(empty == AgentLaunchOptions(remoteControl: true))
        let hostile = AgentLaunchOptions.none.adding(AgentSessionRemoteControl(isOn: true, name: "x; rm -rf ~"))
        #expect(AgentResumeLine.line(for: .claude, sessionID: Self.id, launch: hostile)
            == "claude --resume \(Self.id) --remote-control 'x; rm -rf ~'")
    }
}
