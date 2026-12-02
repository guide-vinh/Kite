import CoreKit
import Foundation
@testable import Kite
import Testing

/// HUBINTRO, what the rail's coordinator tile shows (`CoordinatorTileState`): the pills' rules, attention first.
struct CoordinatorTileStateTests {
    @Test func nothingWhileTheAgentDoesNotRun() {
        let state = CoordinatorTileState.resolve(isAgentRunning: false, agentState: .needsAttention, bellMarked: true)
        #expect(state == .none)
        #expect(!state.isRunning)
        #expect(state.accessibilityValue() == nil)
    }

    @Test func runningIdle() {
        let state = CoordinatorTileState.resolve(isAgentRunning: true, agentState: .idle, bellMarked: false)
        #expect(state == .running)
        #expect(state.working == nil)
    }

    @Test func workingCarriesItsProgress() {
        let state = CoordinatorTileState.resolve(
            isAgentRunning: true, agentState: .working(progress: 40), bellMarked: false
        )
        #expect(state == .working(progress: 40))
        #expect(state.working == TerminalPillAgentMarks.Working(progress: 40))
    }

    @Test func needsYouWinsOverWorkingAndABellMarkCounts() {
        #expect(CoordinatorTileState.resolve(isAgentRunning: true, agentState: .needsAttention, bellMarked: false)
            == .needsYou)
        #expect(CoordinatorTileState.resolve(
            isAgentRunning: true, agentState: .working(progress: nil), bellMarked: true
        ) == .needsYou)
    }

    @Test func voiceOverSaysThePillsWords() {
        let locale = Locale(identifier: "en")
        let bundle = LocalizedBundle.bundle(for: locale)
        #expect(CoordinatorTileState.running.accessibilityValue(bundle: bundle, locale: locale) == "Claude running")
        #expect(CoordinatorTileState.needsYou.accessibilityValue(bundle: bundle, locale: locale) == "Needs you")
    }
}
