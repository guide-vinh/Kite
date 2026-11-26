import Foundation

/// `results.md` of a run: the header, the exit status, the focus-take count and the fresh relaunches, then three
/// sections: Ran (pass / fail), Needs a person (whole checks with the PERSON outcome, and every catalog manual part
/// of the checks in the run, with that check's status), Not run, then Network (the network watch's findings). Each
/// check lists all its screenshot paths.
public enum ResultsMarkdown {
    public static let title = "# Live check results"
    public static let ranHeading = "## Ran (pass / fail)"
    public static let personHeading = "## Needs a person"
    public static let wholeChecksHeading = "### Whole checks"
    public static let manualPartsHeading = "### Manual parts"
    public static let notRunHeading = "## Not run"
    public static let queuedHeading = "## Waiting for focus (queued)"
    public static let queuedNote = "Focus-safe mode: these checks need input and the copy was never frontmost when "
        + "they were tried; nothing was activated. Bring the copy to the front during a run, or check them by hand."
    public static let none = "- none"
    public static let networkHeading = "## Network"
    public static let networkNote = "Internet sockets of the copy's process tree (`lsof -nP -a -p <pids> -i`) after "
        + "each check and during it; any socket stops the run at once (exit 4), unreadable samples are listed."

    static func network(_ findings: [NetworkFinding]) -> [String] {
        findings.isEmpty ? [none] : findings.map(\.markdown)
    }

    /// `screenshots`: check id → the paths of its screenshots, in order; `exitStatus`: the process's final status
    /// (default: the summary's own).
    public static func render(
        _ summary: RunSummary,
        header: [String],
        screenshots: [String: [String]],
        exitStatus: RunExitStatus? = nil
    ) -> String {
        let status = exitStatus ?? summary.exitStatus
        let fresh = summary.freshRelaunches.isEmpty ? "none" : "after " + summary.freshRelaunches
            .joined(separator: ", ")
        var out = [title, ""] + header.map { "- \($0)" } + [
            "- exit status: \(status.rawValue) (\(meaning(of: status)))",
            "- focus takes: \(summary.focusTakes)",
            "- fresh relaunches: \(fresh)",
        ]
        if let reason = summary.abortReason {
            out.append("- aborted: \(ResultLine.singleLine(reason))")
        }
        let ran = summary.lines.filter { $0.outcome.status == "PASS" || $0.outcome.status == "FAIL" }
        let person = summary.lines.filter { $0.outcome.status == "PERSON" }
        let notRun = summary.lines.filter { $0.outcome.status == "NOT RUN" }
        let queued = summary.lines.filter { $0.outcome.status == "QUEUED" }
        out += ["", ranHeading] + items(ran, screenshots)
        out += ["", personHeading, "", wholeChecksHeading] + items(person, screenshots)
        out += ["", manualPartsHeading] + manualParts(summary.lines)
        out += ["", notRunHeading] + items(notRun, screenshots)
        if !queued.isEmpty {
            out += ["", queuedHeading, queuedNote] + items(queued, screenshots)
        }
        out += ["", networkHeading, networkNote] + network(summary.networkFindings)
        out += ["", summary.footer(exitStatus: status)]
        return out.joined(separator: "\n") + "\n"
    }

    public static func meaning(of status: RunExitStatus) -> String {
        switch status {
        case .success: "no check failed"
        case .checkFailed: "at least one check failed"
        case .aborted: "the run was aborted"
        case .setupError: "setup error"
        case .networkUsed: "the copy's process tree opened an internet socket; the run stopped"
        }
    }

    static func items(_ lines: [ResultLine], _ screenshots: [String: [String]]) -> [String] {
        guard !lines.isEmpty else { return [none] }
        return lines.flatMap { line -> [String] in
            let shots = screenshots[line.id] ?? []
            let list = shots.isEmpty ? [] : ["  - screenshots: " + shots.map { "`\(ResultLine.singleLine($0))`" }
                .joined(separator: ", ")]
            return [line.markdown] + list
        }
    }

    static func manualParts(_ lines: [ResultLine]) -> [String] {
        let parts = lines.flatMap { line in
            line.manualParts.map { part in
                "- **\(ResultLine.singleLine(line.id))** \(ResultLine.singleLine(line.title)) "
                    + "(\(line.outcome.status)): \(ResultLine.singleLine(part))"
            }
        }
        return parts.isEmpty ? [none] : parts
    }
}
