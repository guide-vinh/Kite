import CoreKit
import Foundation

/// One point of an AI session's context over time (G6, `AgentContextSampler`): the context in use, with a known window,
/// and when the probe round read it. Memory only.
struct AgentContextSample: Sendable, Equatable {
    let at: ContinuousClock.Instant
    let usage: AgentContextUsage

    /// The share of the window in use, 0…1. A sample is only taken with a known window, so it is never `nil` in
    /// practice; 0 stands in for the impossible case rather than a force unwrap.
    var fraction: Double {
        usage.fraction ?? 0
    }
}
