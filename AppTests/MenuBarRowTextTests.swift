import CoreKit
import Foundation
@testable import Kite
import Testing

/// Step 52: a menu bar row's texts and VoiceOver label in English and Vietnamese (`MenuBarRowText`,
/// `MenuBarRowAccessibility`), from the `MenuBar` table of each `.lproj`.
struct MenuBarRowTextTests {
    private static let start = ContinuousClock.now
    private static let harbor = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)

    private static func row(
        agent: TerminalAgentKind = .claude, state: TerminalAgentState = .idle, since: Int? = 30,
        branch: String? = "main", facts: AgentSessionFacts? = nil
    ) -> MenuBarSessionRow {
        let tab = MenuBarTabFacts(
            tabID: UUID(), title: "✳ fix the login", agent: agent, agentState: state, bellMarked: false,
            stateSince: since.map { start + .seconds($0) }, seenSince: nil, facts: facts
        )
        let project = MenuBarProjectFacts(url: harbor, name: "harbor", branch: branch, agentTabs: [tab])
        return MenuBarSessionRow(
            project: project, tab: tab, moment: MenuBarMoment(
                instant: start,
                date: Date(timeIntervalSinceReferenceDate: 0)
            )
        )
    }

    @Test(arguments: [
        ("en", "Working", "Needs you", "Idle", "Error", "now", "4 min", "2 h"),
        ("vi", "Đang xử lý", "Đang chờ bạn", "Đang nghỉ", "Lỗi", "vừa xong", "4 phút", "2 giờ"),
    ])
    func chipsAndTimes(
        language: String, working: String, needsYou: String, idle: String, error: String, now: String, minutes: String,
        hours: String
    ) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let chip = { (state: MenuBarSessionState) in MenuBarRowText.chip(state, bundle: bundle, locale: locale) }
        #expect(chip(.working(progress: 40)) == working, "the percentage is the ring's")
        #expect(chip(.needsYou(reason: .permission)) == needsYou)
        #expect(chip(.idle) == idle)
        #expect(chip(.error) == error)
        let time = { (seconds: Int64) in MenuBarRowText.time(.seconds(seconds), bundle: bundle, locale: locale) }
        #expect(time(59) == now)
        #expect(time(-5) == now, "a stamp newer than the clock")
        #expect(time(4 * 60 + 59) == minutes)
        #expect(time(2 * 3600 + 30 * 60) == hours)
    }

    @Test(arguments: [
        ("en", "850", "124k", "1M", "1.2M", "62% · 124k/200k", "124k tokens"),
        ("vi", "850", "124k", "1tr", "1,2tr", "62% · 124k/200k", "124k token"),
    ])
    func tokensAndContext(
        language: String, small: String, thousands: String, million: String, millions: String, window: String,
        noWindow: String
    ) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let tokens = { (count: Int) in MenuBarRowText.tokens(count, bundle: bundle, locale: locale) }
        #expect(tokens(850) == small)
        #expect(tokens(124_900) == thousands, "rounded down")
        #expect(tokens(1_000_000) == million)
        #expect(tokens(1_200_000) == millions)
        let context = { (usage: AgentContextUsage) in MenuBarRowText.context(usage, bundle: bundle, locale: locale) }
        #expect(context(AgentContextUsage(usedTokens: 124_000, windowTokens: 200_000)) == window)
        #expect(context(AgentContextUsage(usedTokens: 124_000, windowTokens: nil)) == noWindow)
    }

    @Test(arguments: [
        ("en", "Opus 5.5 · Waiting: permission", "62% · 124k/200k · Opus 5.5 · Running Bash", "Codex"),
        ("vi", "Opus 5.5 · Chờ: cấp quyền", "62% · 124k/200k · Opus 5.5 · Đang chạy Bash", "Codex"),
    ])
    func secondLines(language: String, waiting: String, running: String, bare: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let line = { (row: MenuBarSessionRow) in MenuBarRowText.secondLine(of: row, bundle: bundle, locale: locale) }
        let context = AgentContextUsage(usedTokens: 124_000, windowTokens: 200_000)
        #expect(line(Self.row(facts: .init(status: .waiting(.permission), model: "claude-opus-5-5"))) == waiting)
        let working = AgentSessionFacts(
            status: .working,
            model: "claude-opus-5-5",
            context: context,
            currentTool: "Bash"
        )
        #expect(line(Self.row(facts: working)) == running)
        let idleWithTool = AgentSessionFacts(status: .idle, model: "claude-opus-5-5", currentTool: "Bash")
        #expect(!line(Self.row(facts: idleWithTool)).contains("Bash"), "a tool shows only while it works")
        #expect(line(Self.row(agent: .codex)) == bare, "no facts: the agent's name")
        let waits: [AgentWaitReason] = [.permission, .input, .dialog, .other]
        #expect(Set(waits.map { MenuBarRowText.waiting($0, bundle: bundle, locale: locale) }).count == waits.count)
    }

    @Test(arguments: [
        (
            "en",
            "Claude Code in harbor, fix the login, Needs you, 2 min, context 62%, 124k of 200k tokens, Opus 5.5, "
                + "Waiting: permission, branch main",
            "Codex in harbor, fix the login, Idle, context 124k tokens"
        ),
        (
            "vi",
            "Claude Code trong harbor, fix the login, Đang chờ bạn, 2 phút, ngữ cảnh 62%, 124k trên 200k token, "
                + "Opus 5.5, Chờ: cấp quyền, nhánh main",
            "Codex trong harbor, fix the login, Đang nghỉ, ngữ cảnh 124k token"
        ),
    ])
    func voiceOverSaysStateContextAndDetail(language: String, full: String, bare: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let now = Self.start + .seconds(150)
        let waiting = AgentSessionFacts(
            status: .waiting(.permission), model: "claude-opus-5-5",
            context: AgentContextUsage(usedTokens: 124_000, windowTokens: 200_000)
        )
        let label = { (row: MenuBarSessionRow) in
            MenuBarRowAccessibility.label(of: row, now: now, bundle: bundle, locale: locale)
        }
        #expect(label(Self.row(facts: waiting)) == full)
        let codex = Self.row(
            agent: .codex, since: nil, branch: nil,
            facts: .init(context: AgentContextUsage(usedTokens: 124_000, windowTokens: nil))
        )
        #expect(label(codex) == bare)
    }
}
