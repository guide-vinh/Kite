import Foundation

/// The pass rules of the UX1 live-check plan (audit "Live-check plan", updated by the Peer reports), as pure functions
/// of what the driver measured. Every rule says why in its reason.
public enum PassRules {
    /// A check is as bad as its worst part; a check with no part was not run.
    public static func aggregate(_ subs: [SubResult]) -> CheckStatus {
        guard let worst = subs.map(\.status).max(by: { $0.severity < $1.severity }) else { return .blocked }
        return worst
    }

    /// Timed clicks: pass when every click had a result and the median is within the budget. A click with no result
    /// within the timeout is `nil` and fails the rule ("no result").
    public static func latency(
        _ id: String, what: String, samples: [Double?], budget: Double = Limits.clickBudgetMillis
    ) -> SubResult {
        let measured = samples.compactMap(\.self)
        guard let stats = LatencyStats(measured) else {
            return SubResult(id: id, status: .fail, reason: "\(what): no result within \(Timing.resultTimeout) s")
        }
        let missed = samples.count - measured.count
        if missed > 0 {
            return SubResult(
                id: id, status: .fail,
                reason: "\(what): \(missed) of \(samples.count) clicks had no result; \(stats.text)",
                millis: measured
            )
        }
        let ok = stats.median <= budget
        let verdict = ok ? "within" : "over"
        return SubResult(
            id: id, status: ok ? .pass : .fail,
            reason: "\(what): \(stats.text), \(verdict) the \(Int(budget)) ms budget (AX-observed)", millis: measured
        )
    }

    /// Timed clicks with the cost of the probe that watched them: a probe slower than
    /// `Limits.maxProbeShare` of the budget cannot time the budget, so the part is blocked instead of judged.
    public static func latency(
        _ id: String, what: String, timed: [TimedSample], budget: Double = Limits.clickBudgetMillis
    ) -> SubResult {
        let cost = timed.map(\.probeCost).max() ?? 0
        guard cost <= budget * Limits.maxProbeShare else {
            return .blocked(id, String(
                format: "%@: the AX probe takes %.1f ms, too slow to time a %.0f ms budget",
                what,
                cost,
                budget
            ))
        }
        let result = latency(id, what: what, samples: timed.map(\.millis), budget: budget)
        let note = timed.isEmpty ? "" : String(format: "; probe cost ≤ %.1f ms", cost)
        return SubResult(id: result.id, status: result.status, reason: result.reason + note, millis: result.millis)
    }

    /// Counted hits: pass only when every attempt hit (e.g. 10/10 "+" clicks opened a tab).
    public static func allHits(_ id: String, what: String, expected: Int, observed: Int) -> SubResult {
        let ok = observed == expected
        return SubResult(id: id, status: ok ? .pass : .fail, reason: "\(what): \(observed)/\(expected)")
    }

    /// Keyboard owner after an action.
    public static func focus(_ id: String, what: String, observed: FocusOwner, allowed: Set<FocusOwner>) -> SubResult {
        let ok = allowed.contains(observed)
        let want = allowed.map(\.rawValue).sorted().joined(separator: " or ")
        return SubResult(
            id: id, status: ok ? .pass : .fail, reason: "\(what): keyboard owner \(observed.rawValue) (want \(want))"
        )
    }

    /// Typed text reached the expected element (its AX value gained the text) and not the forbidden one.
    public static func typed(
        _ id: String, what: String, text: String, target: (before: String?, after: String?),
        forbidden: (before: String?, after: String?)? = nil
    ) -> SubResult {
        let reached = gained(text, before: target.before, after: target.after)
        let leaked = forbidden.map { gained(text, before: $0.before, after: $0.after) } ?? false
        if leaked {
            return SubResult(id: id, status: .fail, reason: "\(what): \"\(text)\" also reached the wrong element")
        }
        return SubResult(
            id: id, status: reached ? .pass : .fail,
            reason: "\(what): \"\(text)\" \(reached ? "reached" : "did not reach") the target"
        )
    }

    /// Whether `after` holds more occurrences of `text` than `before` (AX values; nil = unreadable = not gained).
    public static func gained(_ text: String, before: String?, after: String?) -> Bool {
        guard let after else { return false }
        return occurrences(of: text, in: after) > occurrences(of: text, in: before ?? "")
    }

    static func occurrences(of text: String, in haystack: String) -> Int {
        guard !text.isEmpty else { return 0 }
        return haystack.components(separatedBy: text).count - 1
    }

    /// A kept value (scroll offset, frame side) within a tolerance.
    public static func kept(
        _ id: String,
        what: String,
        before: Double?,
        after: Double?,
        tolerance: Double
    ) -> SubResult {
        guard let before, let after else {
            return .blocked(id, "\(what): not readable through AX")
        }
        let ok = abs(before - after) <= tolerance
        return SubResult(
            id: id, status: ok ? .pass : .fail,
            reason: String(format: "%@: before %.3f, after %.3f", what, before, after)
        )
    }

    /// A boolean expectation with its observation.
    public static func expect(_ id: String, _ condition: Bool, _ reason: String) -> SubResult {
        SubResult(id: id, status: condition ? .pass : .fail, reason: reason)
    }
}
