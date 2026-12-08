import Foundation
import LiveCheckCore
import Testing

/// Brief LC2-p1: the pure parts of the AI-session, secure-input and hub checks, and the stubs' content.
struct L2AITests {
    let layout = AgentStubLayout(root: URL(fileURLWithPath: "/tmp/kite-checkout/build/live-check/agent/stubs"))

    @Test func layoutNamesEachInterpreterAfterItsAgentOnly() {
        #expect(layout.problem() == nil)
        #expect(layout.interpreter(.claude)
            .path == "/tmp/kite-checkout/build/live-check/agent/stubs/interp/claude/bash")
        #expect(layout.script(.codex).path == "/tmp/kite-checkout/build/live-check/agent/stubs/bin/codex")
        #expect(layout.cueFile(name: "alpha").lastPathComponent == "alpha.cue")
        for kind in AgentStubKind.allCases {
            #expect(AgentStubLayout.agents(namedBy: layout.interpreter(kind).path) == [kind])
        }
        #expect(AgentStubLayout.agents(namedBy: "/bin/bash").isEmpty)
        #expect(AgentStubLayout.agents(namedBy: "/x/.claude/y/claude-code/bash").isEmpty)
        #expect(AgentStubLayout.agents(namedBy: "/x/Claude/bash") == [.claude])
    }

    @Test func layoutRefusesUnsafeOrAgentNamedRoots() throws {
        let agentNamed = AgentStubLayout(root: URL(fileURLWithPath: "/tmp/codex/build/live-check/agent/stubs"))
        #expect(try #require(agentNamed.problem()).contains("names an agent"))
        let spaced = AgentStubLayout(root: URL(fileURLWithPath: "/tmp/my folder/stubs"))
        #expect(try #require(spaced.problem()).contains("unsafe character"))
        let long = AgentStubLayout(root: URL(fileURLWithPath: "/tmp/" + String(repeating: "a", count: 420)))
        #expect(try #require(long.problem()).contains("bytes"))
        #expect(AgentStubLayout.isSafeName("alpha-2") && !AgentStubLayout.isSafeName("a b"))
        #expect(!AgentStubLayout.isSafeName("") && !AgentStubLayout.isSafeName("x;rm"))
        #expect(!AgentStubLayout.isSafeName(String(repeating: "a", count: Limits.stubNameMaxLength + 1)))
    }

    @Test func scriptRunsOnItsInterpreterAndUsesOnlyBuiltins() {
        let text = AgentStubScript.text(kind: .claude, layout: layout, limitSeconds: 600)
        let lines = text.components(separatedBy: "\n")
        #expect(lines.first == "#!" + layout.interpreter(.claude).path)
        #expect(text.contains("limit=600") && text.contains("trap on_interrupt INT"))
        #expect(text.contains("cue_file='\(layout.control.path)'/\"$name\".cue"))
        let external = ["curl", "nc ", "ssh", "http", "wget", "python", "osascript", "open ", "exec ", "eval",
                        "rm ", "claude ", "codex ", "/dev/tcp", "defaults"]
        let code = lines.dropFirst(2).joined(separator: "\n")
        for word in external {
            #expect(!code.contains(word), "the stub script contains \(word)")
        }
        #expect(code.contains("read -r -s -n 1 -t 1 key"))
        #expect(code.contains("then \(AgentStubScript.allowedExternalProgram) 1; fi"))
    }

    @Test func scriptPrintsTheBannerTitlesAndCueLines() throws {
        let claude = AgentStubScript.text(kind: .claude, layout: layout, limitSeconds: 600)
        #expect(claude.contains("'✻ Claude Code (Kite live-check stub, not the real tool)'"))
        #expect(claude.contains("'  ⎿  Read 1 line'") && claude.contains("'  ? for shortcuts'"))
        #expect(claude.contains("busy) title \"◐ $name\""))
        #expect(claude.contains("idle) title \"✳ $name\""))
        #expect(claude.contains("wait) title \"✳ $name\"; printf '%s\\n' '\(AgentStubScript.waitLine)'; printf '\\a'"))
        #expect(claude.contains("quit) finish ;;"))
        #expect(claude.contains("echo) echoing=1 ;;"))
        #expect(claude.contains("printf '\\n%s\\n' '\(AgentStubScript.returnMark)'; else printf '%s' \"$key\""))
        // live0110: the cue is read before each key, so an `echo` cue written before the start echoes the first key.
        let cueRead = try #require(claude.range(of: "read -r sequence cue")?.lowerBound)
        let keyRead = try #require(claude.range(of: "read -r -s -n 1")?.lowerBound)
        #expect(cueRead < keyRead)
        let codex = AgentStubScript.text(kind: .codex, layout: layout, limitSeconds: 600)
        #expect(codex.contains("busy) title \"⠋ $name\"") && codex.contains("idle) title \"$name\""))
        #expect(V1ClaudeScreen.classify(AgentStubKind.claude.banner.joined(separator: "\n")) == .interface)
        #expect(V1ClaudeScreen.classify(AgentStubScript.waitLine) == .unknown)
    }

    /// USAGE: Kite asks the stub for its version, and puts `--settings` before `--name`.
    @Test func scriptAnswersTheVersionAndReportsUsage() {
        let text = AgentStubScript.text(kind: .claude, layout: layout, limitSeconds: 600)
        #expect(text
            .contains("if [ \"$1\" = \"--version\" ]; then printf '%s\\n' '2.1.332 (Claude Code stub)'; exit 0; fi"))
        #expect(text.contains("then settings=$2; shift 2; fi\nname=session"))
        #expect(text.contains("        usage) report 62 38 7200 ;;") && text
            .contains("usageWeek) report 34 92 7200 ;;"))
        #expect(AgentStubUsage.report(.wait) == nil)
    }

    @Test func cueFileHoldsSequenceAndCue() {
        #expect(AgentStubCue.wait.fileText(sequence: 7) == "7 wait\n")
        #expect(AgentStubCue.allCases.map(\.rawValue) == ["busy", "idle", "wait", "quit", "echo", "paste",
                                                          "usage", "usageNear", "usageWeek", "usageReset"])
        #expect(AgentStubKind.claude.title(name: "beta", busy: false) == "✳ beta")
        #expect(AgentStubKind.codex.title(name: "gamma", busy: false) == "gamma")
    }

    @Test func typedLinesStartOnlyAStubByItsPath() throws {
        let line = try #require(AgentStubCommand.exportAndStart(.claude, name: "alpha", layout: layout))
        let bin = layout.bin.path
        #expect(line == "export PATH='\(bin)':\"$PATH\"; hash -r; '\(bin)/claude' --name alpha")
        let ascii = line.unicodeScalars.allSatisfy(\.isASCII)
        #expect(ascii)
        #expect(AgentStubCommand.startsOnlyAStub(line, layout: layout))
        #expect(!AgentStubCommand.startsOnlyAStub("claude", layout: layout))
        #expect(!AgentStubCommand.startsOnlyAStub("export PATH='\(bin)':\"$PATH\"; hash -r; claude", layout: layout))
        #expect(!AgentStubCommand.startsOnlyAStub("rm -rf x; '\(bin)/claude' --name alpha", layout: layout))
        #expect(AgentStubCommand.start(.codex, name: "bad name", layout: layout) == nil)
        let row = "/s/interp/claude/bash \(bin)/claude --name alpha"
        #expect(AgentStubCommand.isStubRow(row, kind: .claude, name: "alpha", layout: layout))
        #expect(!AgentStubCommand.isStubRow(row, kind: .claude, name: "alph", layout: layout))
        #expect(AgentStubCommand.isAnyStubRow(row, layout: layout) && !AgentStubCommand.isAnyStubRow(
            "zsh",
            layout: layout
        ))
    }

    @Test func whichOutputIsReadButNotItsEcho() {
        let text = "$ \(AgentStubCommand.whichLine)\nL2-which:/s/bin/claude:L2-end\nL2-which:/s/bin/codex:L2-end\n$ "
        #expect(AgentStubCommand.resolvedPaths(in: text) == ["/s/bin/claude", "/s/bin/codex"])
        #expect(AgentStubCommand.resolvedPaths(in: AgentStubCommand.whichLine).isEmpty)
    }

    /// HUB.dash (live0110): a narrow coordinator tab soft-wraps the long stub path; the record is joined again.
    @Test func whichOutputSurvivesSoftWrapsOfTheEchoAndThePath() {
        let echo = wrapped("% \(AgentStubCommand.whichLine)", width: 23)
        let claude = wrapped("L2-which:/var/folders/x/T/agentcheck/agent/stubs/bin/claude:L2-end", width: 23)
        let codex = wrapped("L2-which:/var/folders/x/T/agentcheck/agent/stubs/bin/codex:L2-end", width: 23)
        let text = ([echo, claude, codex].joined(separator: "\n")) + "\n% "
        #expect(AgentStubCommand.resolvedPaths(in: text) == [
            "/var/folders/x/T/agentcheck/agent/stubs/bin/claude",
            "/var/folders/x/T/agentcheck/agent/stubs/bin/codex",
        ])
        #expect(AgentStubCommand.resolvedPaths(in: "L2-which:/s/bin/cla").isEmpty)
        #expect(AgentStubCommand.resolvedPaths(in: "L2-which::L2-end   \n") == [""])
    }

    private func wrapped(_ line: String, width: Int) -> String {
        stride(from: 0, to: line.count, by: width).map { offset in
            let start = line.index(line.startIndex, offsetBy: offset)
            let end = line.index(start, offsetBy: min(width, line.count - offset))
            return String(line[start ..< end])
        }.joined(separator: "\n")
    }

    @Test func iconLabelsFollowTheCatalogPlurals() {
        #expect(L2MenuBarLabels.iconTail(sessions: 0, needing: 0) == "no AI sessions")
        #expect(L2MenuBarLabels.iconTail(sessions: 1, needing: 0) == "1 AI session")
        #expect(L2MenuBarLabels.iconTail(sessions: 3, needing: 1) == "3 AI sessions, 1 needs you")
        #expect(L2MenuBarLabels.iconTail(sessions: 3, needing: 2) == "3 AI sessions, 2 need you")
        #expect(L2MenuBarLabels.iconLabelMatches("KiteAgentCheck: 1 AI session", sessions: 1, needing: 0))
        let usage = ", Claude usage, 5 hours: 62%, Resets 4:40 PM"
        #expect(L2MenuBarLabels.iconLabelMatches("Kite: 1 AI session" + usage, sessions: 1, needing: 0))
        #expect(L2MenuBarLabels.iconLabelMatches("Kite: 2 AI sessions, 1 needs you" + usage, sessions: 2, needing: 1))
        #expect(!L2MenuBarLabels.iconLabelMatches("Kite: 2 AI sessions, 1 needs you" + usage, sessions: 2, needing: 0))
        #expect(!L2MenuBarLabels.iconLabelMatches(": 1 AI session", sessions: 1, needing: 0))
        #expect(!L2MenuBarLabels.iconLabelMatches("Kite: 1 AI session, 1 needs you", sessions: 1, needing: 0))
        #expect(!L2MenuBarLabels.iconLabelMatches(nil, sessions: 0, needing: 0))
    }

    @Test func durationsAreRecognised() {
        for text in ["now", "less than a minute", "4 min", "2 h", "1 h 5 min"] {
            #expect(L2MenuBarLabels.isDuration(text), "\(text)")
        }
        for text in ["branch main", "Opus 5.5", "min", "4 days", "h 5", ""] {
            #expect(!L2MenuBarLabels.isDuration(text), "\(text)")
        }
    }

    @Test func rowLabelsParseIntoTheirParts() throws {
        let beta = try #require(L2MenuBarRow(label: "Claude Code in ahead, beta, Needs you, now, branch main"))
        #expect(beta == L2MenuBarRow(
            agent: "Claude Code", project: "ahead", name: "beta", state: "Needs you", time: "now", branch: "main"
        ))
        #expect(beta.needsUser)
        let full = try #require(L2MenuBarRow(label: "Codex in in-sync, gamma, Working, 40%, 4 min, "
                + "context 62%, 124k of 200k tokens, Running Bash, branch main"))
        #expect(full.state == "Working, 40%" && full.time == "4 min" && full.branch == "main")
        #expect(full.details == ["context 62%", "124k of 200k tokens", "Running Bash"] && !full.needsUser)
        #expect(L2MenuBarRow(label: "in-sync") == nil)
        #expect(L2MenuBarRow(label: "New AI Session") == nil)
        #expect(L2MenuBarRow(label: "Open KiteAgentCheck, x, y") == nil)
        #expect(L2MenuBarRow(label: nil) == nil)
    }

    @Test func expectedOrderPutsNeedingRowsFirstThenRailAndTabs() {
        let sessions = [
            L2MenuBarPlan.Session(name: "alpha", project: "in-sync", tab: 0, kind: .claude, needsUser: false),
            L2MenuBarPlan.Session(name: "gamma", project: "in-sync", tab: 1, kind: .codex, needsUser: false),
            L2MenuBarPlan.Session(name: "beta", project: "ahead", tab: 0, kind: .claude, needsUser: true),
            L2MenuBarPlan.Session(name: "delta", project: "ahead", tab: 1, kind: .codex, needsUser: false),
        ]
        #expect(L2MenuBarPlan.expectedOrder(sessions, rail: ["in-sync", "ahead"]) == [
            "beta",
            "alpha",
            "gamma",
            "delta",
        ])
        #expect(L2MenuBarPlan.expectedOrder(sessions, rail: ["ahead", "in-sync"]) == [
            "beta",
            "delta",
            "alpha",
            "gamma",
        ])
    }

    @Test func keyPlanMatchesTheAppsNavigation() {
        let down = Array(repeating: L2MenuBarPlan.Move.down, count: 4)
        let up = Array(repeating: L2MenuBarPlan.Move.up, count: 4)
        #expect(L2MenuBarPlan.focusedIndex(after: down, count: 3) == 2)
        #expect(L2MenuBarPlan.focusedIndex(after: up, count: 3) == 0)
        #expect(L2MenuBarPlan.focusedIndex(after: [.up], count: 3) == 2)
        #expect(L2MenuBarPlan.focusedIndex(after: [.down], count: 3) == 0)
        #expect(L2MenuBarPlan.focusedIndex(after: [.down, .down, .up], count: 3) == 0)
        #expect(L2MenuBarPlan.focusedIndex(after: [], count: 3) == nil)
        #expect(L2MenuBarPlan.focusedIndex(after: down, count: 0) == nil)
    }
}
