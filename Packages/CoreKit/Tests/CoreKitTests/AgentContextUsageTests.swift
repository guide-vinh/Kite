import CoreKit
import Testing

/// The share of the context window in use (step 52): only with a known window, capped at 1.
struct AgentContextUsageTests {
    @Test func fractionNeedsAWindow() {
        #expect(AgentContextUsage(usedTokens: 50000, windowTokens: nil).fraction == nil)
        #expect(AgentContextUsage(usedTokens: 50000, windowTokens: 0).fraction == nil)
    }

    @Test func fractionIsTheShareCappedAtOne() {
        #expect(AgentContextUsage(usedTokens: 50000, windowTokens: 200_000).fraction == 0.25)
        #expect(AgentContextUsage(usedTokens: 300_000, windowTokens: 200_000).fraction == 1)
    }
}
