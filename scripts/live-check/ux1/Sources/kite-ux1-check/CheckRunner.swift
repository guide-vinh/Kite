import Foundation
import UX1CheckCore

/// Runs checks one by one: activates the copy once at the start, turns a refused event into a "focus lost" fail
/// (never retried), counts focus losses (three end the run), and keeps every sub-result.
@MainActor
final class CheckRunner {
    private(set) var logs: [String: SubLog] = [:]
    private(set) var focusLosses = FocusLossBudget()
    private(set) var notes: [String] = []

    var stopped: Bool {
        focusLosses.isExhausted
    }

    func log(_ id: String) -> SubLog {
        if let existing = logs[id] {
            return existing
        }
        let created = SubLog()
        logs[id] = created
        return created
    }

    func note(_ text: String) {
        notes.append(text)
        print("note: \(text)")
    }

    /// Runs one check body; `ids` are the logs it writes (the first gets errors).
    func run(_ id: String, live: Live, _ body: () throws -> Void) {
        let target = log(id)
        guard !stopped else {
            target.add(.blocked(id + "-run", "not run: the run stopped after \(focusLosses.limit) focus losses"))
            return
        }
        print("\(id) \(CheckCatalog.spec(id)?.title ?? "")")
        do {
            try live.activateCopy()
            try body()
        } catch let lost as FocusLost {
            target.add(SubResult(
                id: id + "-focus",
                status: .fail,
                reason: "focus lost, no event sent: \(lost.description)"
            ))
            if focusLosses.record("\(id): \(lost.description)") {
                note(
                    "focus lost \(focusLosses.limit) times: the run stops (\(focusLosses.losses.joined(separator: "; ")))"
                )
            } else {
                live.pause(Timing.afterFocusLoss)
            }
        } catch let blocked as Blocked {
            target.add(.blocked(id + "-setup", blocked.description))
        } catch {
            target.add(.blocked(id + "-error", "\(error)"))
        }
        live.shoot("\(id)-end", into: target)
    }

    /// Every check of the catalog, in catalog order, with the sub-results they got (none = blocked "not run").
    func outcomes(reasonIfMissing: String) -> [CheckOutcome] {
        CheckCatalog.all.map { spec in
            let subs = logs[spec.id]?.subs ?? []
            return CheckOutcome(
                id: spec.id, title: spec.title,
                subs: subs.isEmpty ? [.blocked(spec.id + "-run", reasonIfMissing)] : subs,
                screenshots: logs[spec.id]?.shots ?? []
            )
        }
    }
}
