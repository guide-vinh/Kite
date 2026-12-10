import CoreKit
import Foundation

/// An AI session's context over time (G6), in memory only. Pure: the caller passes each reading with the time of its
/// injected clock (`TerminalTabsViewModel.agentHooks.clock`), so tests drive it on a fake clock.
///
/// Rules, per `record(_:key:now:)`:
/// - another key (a new terminal session or agent process, a resumed session) starts a fresh series;
/// - an unknown usage, or one without a trusted window (`MenuBarSessionRules.context`), is not recorded and keeps the
///   series (nothing fake, no zero);
/// - a usage equal to the last sample's is not recorded again;
/// - a new value less than `interval` after the last sample waits for a later round (the newest value always reaches
///   the row through the facts; the series only needs its shape);
/// - past `cap` samples, the oldest are dropped.
struct AgentContextSampler: Sendable, Equatable {
    let interval: Duration
    let cap: Int
    private(set) var key: AgentContextSeriesKey?
    private(set) var samples: [AgentContextSample] = []

    init(interval: Duration = Timing.agentContextSampleInterval, cap: Int = Limits.agentContextSampleCap) {
        self.interval = interval
        self.cap = max(1, cap)
    }

    /// Records one probe round's reading; returns whether `samples` changed.
    @discardableResult
    mutating func record(
        _ usage: AgentContextUsage?, key: AgentContextSeriesKey, now: ContinuousClock.Instant
    ) -> Bool {
        var changed = false
        if key != self.key {
            self.key = key
            changed = !samples.isEmpty
            samples = []
        }
        guard let usage = MenuBarSessionRules.context(usage), usage.fraction != nil else {
            return changed
        }
        if let last = samples.last {
            guard last.usage != usage, last.at.duration(to: now) >= interval else {
                return changed
            }
        }
        samples.append(AgentContextSample(at: now, usage: usage))
        if samples.count > cap {
            samples.removeFirst(samples.count - cap)
        }
        return true
    }

    /// No session (the agent ended, the tab restarted): the series and its key are forgotten. Returns whether
    /// `samples` changed.
    @discardableResult
    mutating func reset() -> Bool {
        key = nil
        guard !samples.isEmpty else {
            return false
        }
        samples = []
        return true
    }
}
