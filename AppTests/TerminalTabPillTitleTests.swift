import Foundation
@testable import Kite
import Testing

/// Audit 0.1.10 D8: a Claude tab shows one sparkle, Kite's agent mark, not also Claude's "✳" title mark.
@MainActor
struct TerminalTabPillTitleTests {
    private let fixture = TerminalTestFixture()

    @Test func dropsTheLeadingClaudeMarkOnly() {
        #expect(TerminalTabDisplayTitle.droppingAgentTitleMark("\u{2733} p1") == "p1")
        #expect(TerminalTabDisplayTitle.droppingAgentTitleMark("\u{2733}p1") == "p1")
        #expect(TerminalTabDisplayTitle.droppingAgentTitleMark("p1 \u{2733}") == "p1 \u{2733}")
        #expect(TerminalTabDisplayTitle.droppingAgentTitleMark("\u{2733}") == "\u{2733}")
        #expect(TerminalTabDisplayTitle.droppingAgentTitleMark("claude — Kite") == "claude — Kite")
    }

    @Test func theAgentMarkHidesClaudesOwnMark() async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        let tab = try #require(viewModel.tabs.first)
        let session = try #require(fixture.session(of: tab))
        session.title = "\u{2733} p1"

        #expect(tab.pillTitle(mark: .agent(.claude)) == "p1")
        #expect(tab.pillTitle(agent: .claude) == "p1")
        #expect(tab.pillTitle(agent: nil) == "\u{2733} p1", "without the agent mark the title keeps its own")
        #expect(tab.pillTitle(mark: .running) == "\u{2733} p1")
    }

    @Test func aCustomNameIsShownAsTyped() async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        let tab = try #require(viewModel.tabs.first)
        viewModel.beginRename(id: tab.id)
        viewModel.commitRename(id: tab.id, name: "\u{2733} mine")

        #expect(tab.pillTitle(agent: .claude) == "\u{2733} mine")
    }
}
