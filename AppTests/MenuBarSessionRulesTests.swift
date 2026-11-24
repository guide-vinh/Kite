import CoreKit
import Foundation
@testable import Kite
import Testing

/// Step 52, pure: which source decides a row's state, and its time (`MenuBarSessionRules`), including the PO's
/// screenshot: glyph titles, no state change, one shared seen-since.
struct MenuBarSessionRulesTests {
    private static let start = ContinuousClock.now
    private static let wall = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private static let moment = MenuBarMoment(instant: start, date: wall)

    private static func tab(
        _ title: String = "fix the login", state: TerminalAgentState = .idle, bell: Bool = false,
        stateAt: Int? = nil, seenAt: Int? = nil, outputAt: Int? = nil, facts: AgentSessionFacts? = nil
    ) -> MenuBarTabFacts {
        MenuBarTabFacts(
            tabID: UUID(), title: title, agent: .claude, agentState: state, bellMarked: bell,
            stateSince: stateAt.map { start + .seconds($0) }, seenSince: seenAt.map { start + .seconds($0) },
            lastOutputAt: outputAt.map { start + .seconds($0) }, facts: facts
        )
    }

    private static func state(_ tab: MenuBarTabFacts) -> MenuBarSessionState {
        MenuBarSessionRules.state(of: tab, glyph: AgentTitle(title: tab.title, fallback: "x").glyph, now: start)
    }

    @Test func theToolsStatusDecidesFirst() {
        #expect(Self.state(Self.tab(facts: .init(status: .waiting(.permission)))) == .needsYou(reason: .permission))
        #expect(Self.state(Self.tab(facts: .init(status: .working))) == .working(progress: nil))
        #expect(
            Self.state(Self.tab(state: .working(progress: 30), facts: .init(status: .working))) ==
                .working(progress: 30),
            "the OSC percentage is kept"
        )
        #expect(Self.state(Self.tab("◐ busy", bell: true, facts: .init(status: .idle))) == .idle, "over bell, glyph")
        #expect(Self.state(Self.tab(facts: .init(status: .failed))) == .error)
    }

    /// The root cause of the PO's "Idle" on a waiting row: Kite's own "needs you" ends when the tab is seen, the
    /// tool's file does not.
    @Test func aWaitingFileDoesNotFadeWhenTheTabIsSeen() {
        let seen = Self.tab(state: .idle, bell: false, facts: .init(status: .waiting(.input)))
        #expect(Self.state(seen) == .needsYou(reason: .input))
    }

    @Test func thenTheBellThenOSCThenTheGlyphThenOutput() {
        #expect(Self.state(Self.tab("✳ idle", bell: true)) == .needsYou(reason: nil))
        #expect(Self.state(Self.tab("✳ idle", state: .needsAttention)) == .needsYou(reason: nil))
        #expect(Self.state(Self.tab("✳ idle", state: .working(progress: 40))) == .working(progress: 40))
        #expect(Self.state(Self.tab("◐ fix")) == .working(progress: nil))
        #expect(Self.state(Self.tab("◑ fix")) == .working(progress: nil))
        #expect(Self.state(Self.tab("⠹ codex")) == .working(progress: nil))
        #expect(Self.state(Self.tab("✳ idle", outputAt: -1)) == .idle, "an idle glyph is not overruled by output")
        #expect(Self.state(Self.tab("codex", outputAt: -1)) == .working(progress: nil))
        let recency = Int(Timing.menuBarOutputRecency.components.seconds)
        #expect(Self.state(Self.tab("codex", outputAt: -recency)) == .idle, "output older than the recency")
        #expect(Self.state(Self.tab("codex")) == .idle)
    }

    @Test func theTimeIsTheFirstOneKnown() {
        let since = { (tab: MenuBarTabFacts) in MenuBarSessionRules.since(of: tab, moment: Self.moment) }
        let statusSince = Self.wall.addingTimeInterval(-120)
        let activity = Self.wall.addingTimeInterval(-30)
        let all = Self.tab(
            stateAt: -60, seenAt: -600, outputAt: -5,
            facts: .init(status: .waiting(.permission), statusSince: statusSince, lastActivity: activity)
        )
        #expect(since(all) == Self.start - .seconds(120), "the tool's status time")
        #expect(since(Self.tab(stateAt: -60, seenAt: -600, outputAt: -5)) == Self.start - .seconds(60))
        #expect(since(Self.tab(stateAt: -900, seenAt: -600, outputAt: -5)) == Self.start - .seconds(5))
        let activityOnly = Self.tab(seenAt: -600, outputAt: -5, facts: .init(lastActivity: activity))
        #expect(since(activityOnly) == Self.start - .seconds(30), "the tool's activity over the tab's output")
        #expect(since(Self.tab(seenAt: -600, outputAt: -5)) == Self.start - .seconds(5))
        #expect(since(Self.tab(seenAt: -600)) == Self.start - .seconds(600))
        #expect(since(Self.tab()) == nil)
    }

    /// Used tokens above the window: the window is not trusted, the row shows the tokens alone (no bar, no
    /// percentage, never over 100%). A full window or less keeps it.
    @Test func aWindowSmallerThanTheTokensInUseIsDropped() throws {
        let over = AgentContextUsage(usedTokens: 1_240_000, windowTokens: 1_000_000)
        #expect(MenuBarSessionRules.context(over) == AgentContextUsage(usedTokens: 1_240_000, windowTokens: nil))
        let full = AgentContextUsage(usedTokens: 200_000, windowTokens: 200_000)
        #expect(MenuBarSessionRules.context(full) == full)
        let noWindow = AgentContextUsage(usedTokens: 86400, windowTokens: nil)
        #expect(MenuBarSessionRules.context(noWindow) == noWindow)
        #expect(MenuBarSessionRules.context(nil) == nil)
        let facts = AgentSessionFacts(status: .idle, model: "claude-sonnet-4-5", context: over)
        let row = MenuBarSessionRow(
            project: MenuBarProjectFacts(url: URL(filePath: "/Developer/orchard"), name: "orchard", agentTabs: []),
            tab: Self.tab(facts: facts), moment: Self.moment
        )
        #expect(row.context?.windowTokens == nil)
        #expect(row.context?.fraction == nil, "no bar")
        let english = try LocalizationBundle.bundle(for: "en")
        let line = MenuBarRowText.secondLine(of: row, bundle: english, locale: Locale(identifier: "en"))
        #expect(line == "1.2M tokens · Sonnet 4.5")
    }

    /// The PO's screenshot: "◐ …" and "✳ Hub" titles, no state change, the same seen-since on every row. The busy
    /// row now reads Working, and each row's time is its own.
    @Test func thePOsScreenshotNoLongerReadsIdleFourMinutesEverywhere() {
        let projects = [
            MenuBarProjectFacts(url: URL(filePath: "/Developer/Hub"), name: "Hub", agentTabs: [
                Self.tab("✳ Hub", seenAt: -240, outputAt: -200),
            ]),
            MenuBarProjectFacts(url: URL(filePath: "/Developer/harbor"), name: "harbor", agentTabs: [
                Self.tab("◐ agent-review", seenAt: -240, outputAt: -1),
                Self.tab("✳ agent-tests", seenAt: -240, outputAt: -90),
            ]),
        ]
        let snapshot = MenuBarSessionsSnapshot(projects: projects, moment: Self.moment)
        #expect(snapshot.rows.map(\.name) == ["Hub", "agent-review", "agent-tests"])
        #expect(snapshot.rows.map(\.state) == [.idle, .working(progress: nil), .idle])
        #expect(Set(snapshot.rows.compactMap(\.since)).count == 3, "each row's own time")
        #expect(snapshot.groups.map(\.showsHeader) == [false, true])
    }
}
