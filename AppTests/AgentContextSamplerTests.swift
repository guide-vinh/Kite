import CoreKit
import Foundation
@testable import Kite
import Testing

/// G6: an AI session's context over time on a fake clock (`AgentContextSampler`): the sampling interval, the cap,
/// unchanged values, unknown usage, and a fresh series for a new terminal session, a new agent or a resumed session.
struct AgentContextSamplerTests {
    private static let start = ContinuousClock.now
    private static let wall = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private static let terminal = UUID()
    private static let key = Self.key(pid: 42)

    private static func key(pid: Int32, terminal: UUID = terminal, startedAt: Date = wall) -> AgentContextSeriesKey {
        AgentContextSeriesKey(
            terminalSessionID: terminal, process: AgentProcessIdentity(pid: pid, startedAt: startedAt, kind: .claude)
        )
    }

    private static func usage(_ used: Int, window: Int? = 200_000) -> AgentContextUsage {
        AgentContextUsage(usedTokens: used, windowTokens: window)
    }

    /// The fake clock: `seconds` after the start.
    private static func at(_ seconds: Int) -> ContinuousClock.Instant {
        start + .seconds(seconds)
    }

    @Test func theFirstReadingIsSampledAndLaterOnesWaitForTheInterval() {
        var sampler = AgentContextSampler(interval: .seconds(30), cap: 10)
        let changed1 = sampler.record(Self.usage(10000), key: Self.key, now: Self.at(0))
        #expect(changed1)
        let changed2 = sampler.record(Self.usage(20000), key: Self.key, now: Self.at(2))
        #expect(!changed2, "2 s after the last sample")
        let changed3 = sampler.record(Self.usage(30000), key: Self.key, now: Self.at(29))
        #expect(!changed3)
        let changed4 = sampler.record(Self.usage(40000), key: Self.key, now: Self.at(30))
        #expect(changed4, "the interval has passed")
        #expect(sampler.samples.map(\.usage.usedTokens) == [10000, 40000])
        #expect(sampler.samples.map(\.at) == [Self.at(0), Self.at(30)])
    }

    @Test func anUnchangedValueIsNotSampledAgain() {
        var sampler = AgentContextSampler(interval: .seconds(30), cap: 10)
        sampler.record(Self.usage(10000), key: Self.key, now: Self.at(0))
        let changed5 = sampler.record(Self.usage(10000), key: Self.key, now: Self.at(60))
        #expect(!changed5)
        let changed6 = sampler.record(Self.usage(10000), key: Self.key, now: Self.at(600))
        #expect(!changed6)
        let changed7 = sampler.record(Self.usage(5000), key: Self.key, now: Self.at(630))
        #expect(changed7, "a drop (/compact) is a change")
        #expect(sampler.samples.map(\.usage.usedTokens) == [10000, 5000])
    }

    @Test func theCapDropsTheOldestSamples() {
        var sampler = AgentContextSampler(interval: .seconds(30), cap: 3)
        for step in 0 ..< 5 {
            sampler.record(Self.usage(1000 * (step + 1)), key: Self.key, now: Self.at(30 * step))
        }
        #expect(sampler.samples.map(\.usage.usedTokens) == [3000, 4000, 5000])
    }

    @Test func theDefaultsAreTheNamedConstants() {
        let sampler = AgentContextSampler()
        #expect(sampler.interval == Timing.agentContextSampleInterval)
        #expect(sampler.cap == Limits.agentContextSampleCap)
    }

    @Test func unknownUsageIsNeverSampledAndKeepsTheSeries() {
        var sampler = AgentContextSampler(interval: .seconds(30), cap: 10)
        let changed8 = sampler.record(nil, key: Self.key, now: Self.at(0))
        #expect(!changed8, "unknown: no fake zero")
        let changed9 = sampler.record(Self.usage(10000, window: nil), key: Self.key, now: Self.at(30))
        #expect(!changed9, "no window")
        let changed10 = sampler.record(Self.usage(250_000), key: Self.key, now: Self.at(60))
        #expect(!changed10, "a window that is exceeded")
        #expect(sampler.samples.isEmpty)
        sampler.record(Self.usage(10000), key: Self.key, now: Self.at(90))
        let changed11 = sampler.record(nil, key: Self.key, now: Self.at(120))
        #expect(!changed11)
        #expect(sampler.samples.count == 1, "kept through an unknown reading")
    }

    @Test(arguments: [
        AgentContextSamplerTests.key(pid: 43), // A new agent in the same shell.
        AgentContextSamplerTests.key(pid: 42, terminal: UUID()), // The shell restarted.
        AgentContextSamplerTests
            .key(
                pid: 42,
                startedAt: AgentContextSamplerTests.wall
                    .addingTimeInterval(900)
            ), // A reused pid: a resumed session (G4) after a quit.
    ])
    func anotherSessionStartsAFreshSeries(next: AgentContextSeriesKey) {
        var sampler = AgentContextSampler(interval: .seconds(30), cap: 10)
        sampler.record(Self.usage(150_000), key: Self.key, now: Self.at(0))
        sampler.record(Self.usage(170_000), key: Self.key, now: Self.at(30))
        let changed12 = sampler.record(Self.usage(170_000), key: next, now: Self.at(31))
        #expect(changed12, "no interval wait, no de-dup")
        #expect(sampler.samples.map(\.usage.usedTokens) == [170_000])
        #expect(sampler.key == next)
    }

    @Test func aNewSessionWithUnknownUsageStillClearsTheOldSeries() {
        var sampler = AgentContextSampler(interval: .seconds(30), cap: 10)
        sampler.record(Self.usage(150_000), key: Self.key, now: Self.at(0))
        let changed13 = sampler.record(nil, key: Self.key(pid: 43), now: Self.at(5))
        #expect(changed13)
        #expect(sampler.samples.isEmpty)
    }

    @Test func resetForgetsTheSeriesAndItsKey() {
        var sampler = AgentContextSampler(interval: .seconds(30), cap: 10)
        let changed14 = sampler.reset()
        #expect(!changed14, "nothing to forget")
        sampler.record(Self.usage(150_000), key: Self.key, now: Self.at(0))
        let changed15 = sampler.reset()
        #expect(changed15)
        #expect(sampler.samples.isEmpty)
        #expect(sampler.key == nil)
        let changed16 = sampler.record(Self.usage(150_000), key: Self.key, now: Self.at(1))
        #expect(changed16, "the same session starts over")
    }
}
