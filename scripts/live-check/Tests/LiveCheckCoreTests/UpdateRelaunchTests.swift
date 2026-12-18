import Foundation
import LiveCheckCore
import Testing

/// AR.relaunch / UW.wait: the catalog rows, the hook command, the fixture's PATH and files, the pid record and the
/// resume-line reader.
struct UpdateRelaunchTests {
    static let ids = ["AR.relaunch", "AR.sparkle", "UW.wait"]
    private static let id = "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10"
    private let fixture = UpdateRelaunchFixture(layout: AgentStubLayout(root: URL(filePath: "/agent/stubs")))

    @Test func theCatalogHasBothChecksAutomated() throws {
        let catalog = CheckCatalog()
        for id in Self.ids {
            let check = try #require(catalog.check(id: id))
            #expect(check.requirement == .automated)
            #expect(check.manualParts.isEmpty)
        }
    }

    @Test func theHookCommandIsTheUpdateRelaunch() {
        let info = CopyHook.updateRelaunchCommand(id: "c1", pid: 42)
        #expect(info[CopyHook.Field.kind] as? String == "updateRelaunch")
        #expect(info[CopyHook.Field.id] as? String == "c1")
        #expect((info[CopyHook.Field.pid] as? NSNumber)?.int32Value == 42)
        #expect(info[CopyHook.Field.characters] as? String == "", "the app's command reader needs the field")
    }

    @Test func theSheetButtonCommandNamesTheButton() {
        let info = CopyHook.sheetButtonCommand("Terminate", id: "c2", pid: 7)
        #expect(info[CopyHook.Field.kind] as? String == "sheetButton")
        #expect(info[CopyHook.Field.characters] as? String == "Terminate")
        #expect((info[CopyHook.Field.pid] as? NSNumber)?.int32Value == 7)
    }

    @Test func pathHoldsOnlyTheStubsAndTheSystemFolders() {
        #expect(fixture.path == "/agent/stubs/bin:/usr/bin:/bin:/usr/sbin:/sbin")
        #expect(fixture.launchEnvironment == ["SHELL": "/agent/stubs/shell/zsh"])
        let wrapper = fixture.shellWrapperText(zsh: "/bin/zsh")
        #expect(wrapper.hasPrefix("#!/bin/sh\n"))
        #expect(wrapper.contains("KITE_USER_ZDOTDIR='/agent/stubs/zdotdir'"))
        #expect(wrapper.contains("ZDOTDIR='/agent/stubs/zdotdir'"))
        #expect(wrapper.contains("exec '/bin/zsh' -l \"$@\""))
        for name in [".zshenv", ".zshrc"] {
            let text = fixture.zshFileText(name)
            #expect(text.contains("export PATH='/agent/stubs/bin:/usr/bin:/bin:/usr/sbin:/sbin'"))
            #expect(text.contains("export CLAUDE_CONFIG_DIR='/agent/stubs/claude-config'"))
        }
        #expect(!fixture.zshFileText(".zprofile").contains("PATH"))
    }

    @Test func thePidRecordHasClaudesFields() throws {
        let started = Date(timeIntervalSince1970: 1_764_800_000.123)
        let data = try UpdateRelaunchFixture.pidRecord(sessionID: Self.id, cwd: "/agent/in-sync", startedAt: started)
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(object["sessionId"] as? String == Self.id)
        #expect(object["cwd"] as? String == "/agent/in-sync")
        #expect((object["startedAt"] as? NSNumber)?.int64Value == 1_764_800_000_123)
    }

    /// RCRESUME2: the third AR stub's pid file says Remote Control was turned on inside the session; the others don't.
    @Test func thePidRecordCanSayRemoteControlIsOn() throws {
        let started = Date(timeIntervalSince1970: 1_764_800_000)
        let plain = try UpdateRelaunchFixture.pidRecord(sessionID: Self.id, cwd: "/agent", startedAt: started)
        let plainObject = try #require(try JSONSerialization.jsonObject(with: plain) as? [String: Any])
        #expect(plainObject["bridgeSessionId"] == nil && plainObject["name"] == nil)
        let data = try UpdateRelaunchFixture.pidRecord(
            sessionID: Self.id, cwd: "/agent", startedAt: started, remoteControlName: "arfile"
        )
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect((object["bridgeSessionId"] as? String)?.isEmpty == false)
        #expect(object["name"] as? String == "arfile")
        let resumed = "/agent/interp/claude /agent/stubs/bin/claude --resume \(Self.id) --remote-control arfile"
        #expect(UpdateRelaunchFixture.carriesRemoteControl(resumed, named: "arfile"))
        #expect(!UpdateRelaunchFixture.carriesRemoteControl(resumed, named: "arhub"))
        #expect(!UpdateRelaunchFixture.carriesRemoteControl("/agent/stubs/bin/claude --resume x", named: "arfile"))
    }

    @Test func theResumedIDIsReadFromTheStubsArguments() {
        let interp = "/agent/stubs/interp/claude/bash"
        #expect(fixture.resumedSessionID(arguments: "\(interp) /agent/stubs/bin/claude --resume \(Self.id)") == Self.id)
        #expect(fixture.resumedSessionID(arguments: "\(interp) /agent/stubs/bin/claude --resume '\(Self.id)'")
            == Self.id)
        #expect(fixture.resumedSessionID(arguments: "\(interp) /agent/stubs/bin/claude --name one") == nil)
        #expect(fixture.resumedSessionID(arguments: "/usr/local/bin/claude --resume \(Self.id)") == nil)
        #expect(fixture.resumedSessionID(arguments: "\(interp) /agent/stubs/bin/claude --resume") == nil)
    }

    @Test func theNextBuildIsOneMore() {
        #expect(UpdateRelaunchFixture.nextBuild(after: "13") == "14")
        #expect(UpdateRelaunchFixture.nextBuild(after: "1.2") == nil)
    }

    @Test func theResumeCarriesRemoteControlAndTheFolder() {
        let resumed = "/agent/interp/claude /agent/stubs/bin/claude --settings /tmp/s.json --resume \(Self.id)"
            + " --remote-control arhub --add-dir /agent/fixtures/in sync"
        let folder = "/agent/fixtures/in sync"
        #expect(UpdateRelaunchFixture.carriesLaunchOptions(resumed, remoteControlName: "arhub", folder: folder))
        #expect(UpdateRelaunchFixture.carriesRemoteControl(resumed))
        let plain = "/agent/interp/claude /agent/stubs/bin/claude --resume \(Self.id)"
        #expect(!UpdateRelaunchFixture.carriesLaunchOptions(
            plain,
            remoteControlName: "arhub",
            folder: "/agent/fixtures"
        ))
        #expect(!UpdateRelaunchFixture.carriesRemoteControl(plain))
        #expect(!UpdateRelaunchFixture.carriesRemoteControl(plain + " --remote-control-session-name-prefix x"))
    }

    @Test func aStubStartsWithQuotedExtraWordsOnly() {
        let root = "/tmp/kite-checkout/build/live-check/agent/stubs"
        let layout = AgentStubLayout(root: URL(fileURLWithPath: root))
        let line = AgentStubCommand.start(.claude, name: "arone", layout: layout, extra: ["--remote-control", "/a b"])
        #expect(line == "'\(root)/bin/claude' --name arone '--remote-control' '/a b'")
        let typed = AgentStubCommand.exportAndStart(.claude, name: "arone", layout: layout, extra: ["/a b"]) ?? ""
        #expect(AgentStubCommand.startsOnlyAStub(typed, layout: layout))
        for word in ["it's", "a;b", "a\\b", "", "Dự án", "a\nb"] {
            #expect(AgentStubCommand.start(.claude, name: "arone", layout: layout, extra: [word]) == nil)
        }
        let row = "/agent/interp/claude \(root)/bin/claude --name arone --remote-control arhub"
        #expect(AgentStubCommand.isStubRow(row, kind: .claude, name: "arone", layout: layout))
        #expect(!AgentStubCommand.isStubRow(row, kind: .claude, name: "aron", layout: layout))
    }
}
