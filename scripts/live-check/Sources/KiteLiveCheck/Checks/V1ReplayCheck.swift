import Foundation
import LiveCheckCore

/// V1.replay: `make -C <main checkout> replay-claude` (headless, no input to the copy; the catalog's prerequisite
/// turns it into "needs a person" when `recordings/claude/scrubbed` is absent). Pass per `V1ReplaySummary`: exit 0,
/// the done line, and a report line for every recording. The reports (screen text) stay in
/// `recordings/claude/reports/`; only file names and counts go into the result.
struct V1ReplayCheck: Check {
    let id = "V1.replay"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let make = try context.tools.tool("make")
        context.log("make -C \(context.paths.root.path) replay-claude (headless)")
        let result = try await context.tools.shell.run(
            make, ["-C", context.paths.root.path, "replay-claude"], timeout: Timing.replayTimeout
        )
        let summary = V1ReplaySummary(output: result.output + "\n" + result.errorOutput)
        let detail = "exit \(result.status), done line: \(summary.doneCount.map { "\($0) recording(s)" } ?? "absent")"
            + (summary.files.isEmpty ? "" : "; reports: " + summary.files.joined(separator: ", "))
        guard result.succeeded else {
            return .fail("make replay-claude failed | \(detail)")
        }
        return summary.passes ? .pass(detail) : .fail("a recording wrote no report | \(detail)")
    }
}
