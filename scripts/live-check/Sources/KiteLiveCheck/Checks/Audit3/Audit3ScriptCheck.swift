import Foundation
import LiveCheckCore

/// A3.script (AUDIT3, classic mode): runs the step file named by `A3_SCRIPT` (one step per line, `#` comments), so the
/// auditor can walk a feature as a user would without a new check per scenario. Steps are listed in `Audit3Steps`.
/// A step that fails (element not found, AX error) is logged and recorded as a failed fact, and the walk goes on; a
/// focus loss, a locked screen or an aborted run stops it at once.
struct Audit3ScriptCheck: Check {
    let id = "A3.script"
    static let environmentKey = "A3_SCRIPT"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        guard let path = ProcessInfo.processInfo.environment[Self.environmentKey], !path.isEmpty else {
            return .notRun("no step file: set \(Self.environmentKey)")
        }
        let text = try String(contentsOfFile: path, encoding: .utf8)
        let steps = Audit3Steps(context: context)
        var verdict = EditorVerdict()
        for (index, raw) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#") else { continue }
            context.log("step \(index + 1): \(line)")
            let before = (verdict.passed.count, verdict.failed.count)
            defer { Self.logExpectations(of: verdict, after: before, in: context) }
            do {
                try await steps.run(line, verdict: &verdict)
            } catch let error as InputGateError {
                switch error {
                case .focusLost, .runAborted, .screenLocked, .needsFocus, .needsIdle:
                    throw error
                default:
                    context.log("step \(index + 1) failed: \(error.localizedDescription)")
                    verdict.expect(false, "line \(index + 1) `\(line)`: \(error.localizedDescription)")
                }
            } catch let error as HarnessError where error.isAbort {
                throw error
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                context.log("step \(index + 1) failed: \(error.localizedDescription)")
                verdict.expect(false, "line \(index + 1) `\(line)`: \(error.localizedDescription)")
            }
        }
        return verdict.outcome
    }

    /// BASICS2: each expectation of a step in the log, under its row.
    private static func logExpectations(
        of verdict: EditorVerdict, after before: (passed: Int, failed: Int), in context: CheckContext
    ) {
        for fact in verdict.passed.dropFirst(before.passed) {
            context.log("EXPECT ok: \(fact)")
        }
        for fact in verdict.failed.dropFirst(before.failed) {
            context.log("EXPECT FAILED: \(fact)")
        }
    }
}
