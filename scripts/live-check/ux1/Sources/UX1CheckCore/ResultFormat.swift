import Foundation

/// The evidence files' text: `results.tsv` (one line per sub-check) and `summary.md` (per check, then the run notes).
public enum ResultFormat {
    public static let tsvHeader = "check\tsub\tstatus\tmillis\treason"

    public static func tsvLines(_ outcome: CheckOutcome) -> [String] {
        outcome.subs.map { sub in
            let millis = sub.millis.map { String(format: "%.1f", $0) }.joined(separator: ",")
            return [outcome.id, sub.id, sub.status.rawValue, millis, clean(sub.reason)].joined(separator: "\t")
        }
    }

    public static func summary(_ outcomes: [CheckOutcome], notes: [String], header: [String]) -> String {
        var lines = ["# UX1 live check", ""] + header.map { "- \($0)" } + [""]
        lines.append("| Check | Status | Title |")
        lines.append("|---|---|---|")
        for outcome in outcomes {
            lines.append("| \(outcome.id) | \(outcome.status.rawValue) | \(outcome.title) |")
        }
        for outcome in outcomes {
            lines.append("")
            lines.append("## \(outcome.id) \(outcome.title): \(outcome.status.rawValue)")
            for sub in outcome.subs {
                lines.append("- \(sub.id) **\(sub.status.rawValue)**: \(sub.reason)")
            }
            if !outcome.screenshots.isEmpty {
                lines.append("- screenshots: " + outcome.screenshots.joined(separator: ", "))
            }
        }
        if !notes.isEmpty {
            lines += ["", "## Run notes"] + notes.map { "- \($0)" }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// The run's exit status: 0 all pass, 1 any fail, 2 any blocked (or the run stopped), 3 only needs left.
    public static func exitCode(_ outcomes: [CheckOutcome], stopped: Bool) -> Int32 {
        let statuses = outcomes.map(\.status)
        if statuses.contains(.fail) {
            return 1
        }
        if stopped || statuses.contains(.blocked) || outcomes.isEmpty {
            return 2
        }
        if statuses.contains(.needs) {
            return 3
        }
        return 0
    }

    static func clean(_ text: String) -> String {
        text.replacingOccurrences(of: "\t", with: " ").replacingOccurrences(of: "\n", with: " ")
    }
}
