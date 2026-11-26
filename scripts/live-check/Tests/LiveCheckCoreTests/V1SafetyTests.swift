import Foundation
import LiveCheckCore
import Testing

@Suite("V1 Claude screen")
struct V1ClaudeScreenTests {
    @Test func classifies() {
        #expect(V1ClaudeScreen.classify("zsh: command not found: claude") == .notFound)
        #expect(V1ClaudeScreen.classify("Do you trust the files in this folder?\n1. Yes, proceed") == .trustQuestion)
        #expect(V1ClaudeScreen.classify("Yes, I trust this folder") == .trustQuestion)
        #expect(V1ClaudeScreen.classify("✻ Welcome to Claude Code!\n> \n? for shortcuts") == .interface)
        #expect(V1ClaudeScreen.classify("% claude") == .unknown)
        #expect(V1ClaudeScreen.trustQuestion.isClaudeInterface && V1ClaudeScreen.interface.isClaudeInterface)
        #expect(!V1ClaudeScreen.unknown.isClaudeInterface && !V1ClaudeScreen.notFound.isClaudeInterface)
    }
}

@Suite("V1 process tree")
struct V1ProcessTreeTests {
    static let output = """
      100     1 /tmp/agent/KiteAgentCheck.app/Contents/MacOS/KiteAgentCheck
      200   100 -zsh
      300   200 claude
      400     1 claude --other-user-session
      500   100 -zsh
      600   500 node /opt/lib/node_modules/@anthropic-ai/claude-code/cli.js
      700   500 sleep 1
    """

    @Test func descendantsOnly() {
        let tree = V1ProcessTree(psOutput: Self.output)
        #expect(Set(tree.descendants(of: 100).map(\.pid)) == [200, 300, 500, 600, 700])
        #expect(tree.descendants(of: 700).isEmpty)
    }

    @Test func claudeUnderTheCopyInEveryInstallShape() {
        let tree = V1ProcessTree(psOutput: Self.output)
        #expect(tree.hasDescendant(of: 200, named: "claude"))
        #expect(tree.hasDescendant(of: 500, named: "claude"))
        #expect(!tree.hasDescendant(of: 700, named: "claude"))
        let idle = V1ProcessTree(psOutput: "  100 1 /x/KiteAgentCheck\n  200 100 -zsh\n  400 1 claude")
        #expect(!idle.hasDescendant(of: 100, named: "claude"))
        #expect(V1ProcessTree(psOutput: "  1 0 /x/bin/claude").hasDescendant(of: 0, named: "claude"))
    }
}

@Suite("V1 shared helpers")
struct V1SharedHelperTests {
    @Test func namedActions() {
        #expect(V1ActionName.matches("Name:Close Project\nTarget:0x0\nSelector:(null)", "Close Project"))
        #expect(V1ActionName.matches("Name:Close Tab", "Close Tab"))
        #expect(!V1ActionName.matches("Name:Close Project…\nTarget:0x0", "Close Project"))
        #expect(!V1ActionName.matches("AXPress", "Close Tab"))
    }

    @Test func threeReadingsAreStrict() {
        let copy = "com.kite.app.agentcheck"
        #expect(FrontmostResolution.combined([copy, copy, copy], copyBundleID: copy) == copy)
        #expect(FrontmostResolution.combined([nil, copy, copy], copyBundleID: copy) == copy)
        #expect(FrontmostResolution.combined([nil, copy, "com.a"], copyBundleID: copy) == "com.a")
        #expect(FrontmostResolution.combined([copy, "com.b", nil], copyBundleID: copy) == "com.b")
        #expect(FrontmostResolution.combined([nil, nil, nil], copyBundleID: copy) == nil)
        #expect(FrontmostResolution.combined([nil, nil, copy], copyBundleID: copy) == copy)
    }

    @Test func jsonDefaultsAreWrittenAsData() throws {
        #expect(try DefaultsValue.parse("json:\"kite\"") == .data(Data("\"kite\"".utf8)))
        #expect(try DefaultsValue.parse("json:\"kite\"").arguments == ["-data", "226b69746522"])
        #expect(throws: UsageError.self) { try DefaultsValue.parse("json:[not json") }
        let entry = try DefaultsEntry.parse("terminal.engine=json:\"kite\"")
        #expect(entry.writeArguments(domain: "com.kite.app.agentcheck")
            == ["write", "com.kite.app.agentcheck", "terminal.engine", "-data", "226b69746522"])
    }

    @Test func v1LabelsMatchTheCatalogKeysTheyName() {
        #expect(V1Labels.newTerminalTabMenu == ["File", "New Terminal Tab"])
        #expect(V1Labels.switchProjectMenu == ["Window", "Switch Project…"])
        #expect(V1Labels.kiteEngineJSON == "\"kite\"")
    }

    @Test func switchPollIsAtMostFiveMilliseconds() {
        #expect(Timing.switchPollInterval <= .milliseconds(5))
        #expect(Timing.launchPollInterval <= .milliseconds(5))
        #expect(Limits.v1TerminalTabCount >= Limits.v1ProjectCount)
    }
}
