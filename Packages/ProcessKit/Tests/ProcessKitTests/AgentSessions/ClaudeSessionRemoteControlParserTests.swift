import CoreKit
import Foundation
@testable import ProcessKit
import Testing

/// RCRESUME2: Remote Control from Claude Code's internal `sessions/<pid>.json` (fixtures and inline bytes, never the
/// real `~/.claude`): a non-empty `bridgeSessionId` is on, `name` is the session name, junk is `nil`.
struct ClaudeSessionRemoteControlParserTests {
    private static func parse(_ json: String) -> AgentSessionRemoteControl? {
        ClaudeSessionRemoteControlParser.remoteControl(in: Data(json.utf8))
    }

    @Test func aBridgeWithExtraKeysIsOnWithTheName() throws {
        let data = try Data(contentsOf: AgentSessionSandbox.fixture("pid-remote-control.json"))
        #expect(ClaudeSessionRemoteControlParser.remoteControl(in: data)
            == AgentSessionRemoteControl(isOn: true, name: "Sample hub"))
    }

    @Test func noBridgeIsOffWithTheName() throws {
        let data = try Data(contentsOf: AgentSessionSandbox.fixture("pid-idle.json"))
        let parsed = try #require(ClaudeSessionRemoteControlParser.remoteControl(in: data))
        #expect(!parsed.isOn)
    }

    @Test func aMissingOrEmptyNameIsNoName() {
        #expect(Self.parse(#"{"bridgeSessionId":"session_x"}"#) == AgentSessionRemoteControl(isOn: true))
        #expect(Self.parse(#"{"bridgeSessionId":"session_x","name":""}"#) == AgentSessionRemoteControl(isOn: true))
    }

    @Test func anEmptyNullOrOddlyShapedBridgeIsOff() {
        for bridge in [#""""#, "null", "42", "true", #"{"id":"x"}"#, #"["x"]"#] {
            #expect(
                Self.parse(#"{"bridgeSessionId":\#(bridge),"name":"n"}"#)
                    == AgentSessionRemoteControl(isOn: false, name: "n"),
                "bridge \(bridge)"
            )
        }
        #expect(Self.parse(#"{"bridgeSessionId":"session_x","name":7}"#) == AgentSessionRemoteControl(isOn: true))
    }

    @Test func junkIsNil() throws {
        for junk in ["", "not json", "[1,2]", "\"text\"", #"{"bridgeSessionId":"session_x""#] {
            #expect(Self.parse(junk) == nil, "junk \(junk)")
        }
        let corrupt = try Data(contentsOf: AgentSessionSandbox.fixture("pid-corrupt.json"))
        #expect(ClaudeSessionRemoteControlParser.remoteControl(in: corrupt) == nil)
    }
}
