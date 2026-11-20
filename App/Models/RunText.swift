import CoreKit
import Foundation

/// The Run segment's composed texts (step 47) in a given language (`bundle` from `LocalizedBundle`, `locale`), so the
/// views follow SwiftUI's `\.locale` and tests can check each language. Table `Run`.
enum RunText {
    /// Between the summary's task name and its state.
    static let nameSeparator = " — "
    /// Between the summary's parts.
    static let partSeparator = " · "

    /// The Problems summary: "build — Failed (exit 2) · Errors: 2, warnings: 1 · 12 more not shown".
    static func summary(of record: RunRecord, bundle: Bundle = .main, locale: Locale = .current) -> String {
        var parts = [record.task.name + nameSeparator + state(record.state, bundle: bundle, locale: locale)]
        if let problems = record.problems {
            parts.append(counts(
                errors: problems.errorCount, warnings: problems.warningCount, bundle: bundle, locale: locale
            ))
            if problems.omittedCount > 0 {
                parts.append(omitted(problems.omittedCount, bundle: bundle, locale: locale))
            }
        }
        return parts.joined(separator: partSeparator)
    }

    /// "Running…", "Succeeded", "Failed (exit 2)", "Ended without a result", "Read from output".
    static func state(_ state: RunState, bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch state {
        case .running:
            String(localized: "run.state.running", table: "Run", bundle: bundle, locale: locale)
        case .succeeded:
            String(localized: "run.state.succeeded", table: "Run", bundle: bundle, locale: locale)
        case let .failed(exitStatus):
            String(localized: "run.state.failed \(Int(exitStatus))", table: "Run", bundle: bundle, locale: locale)
        case .endedWithoutResult:
            String(localized: "run.state.ended", table: "Run", bundle: bundle, locale: locale)
        case .readFromOutput:
            String(localized: "run.state.readFromOutput", table: "Run", bundle: bundle, locale: locale)
        }
    }

    /// "Errors: 2, warnings: 1".
    static func counts(errors: Int, warnings: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "run.problems.counts \(errors) \(warnings)", table: "Run", bundle: bundle, locale: locale)
    }

    /// "12 more not shown".
    static func omitted(_ count: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "run.problems.omitted \(count)", table: "Run", bundle: bundle, locale: locale)
    }

    /// A group's header ("Make", "Scripts", "Swift").
    static func group(_ group: RunTaskGroup, bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch group {
        case .make: String(localized: "run.group.make", table: "Run", bundle: bundle, locale: locale)
        case .scripts: String(localized: "run.group.scripts", table: "Run", bundle: bundle, locale: locale)
        case .swift: String(localized: "run.group.swift", table: "Run", bundle: bundle, locale: locale)
        }
    }

    /// A problem row's help: the full message and the path; for an unresolved row, also why it does not open.
    static func help(of row: RunProblemRow, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let place = "\(row.helpPath):\(row.position)"
        guard case let .unresolved(reason) = row.location else {
            return row.problem.message + "\n" + place
        }
        return row.problem.message + "\n" + place + "\n" + unresolved(reason, bundle: bundle, locale: locale)
    }

    /// Why an unresolved row does not open.
    static func unresolved(_ reason: ProblemUnresolvedReason, bundle: Bundle = .main, locale: Locale = .current)
        -> String
    {
        switch reason {
        case .missing:
            String(localized: "run.problem.unresolved.missing", table: "Run", bundle: bundle, locale: locale)
        case .outsideProject:
            String(localized: "run.problem.unresolved.outsideProject", table: "Run", bundle: bundle, locale: locale)
        case .notARegularFile:
            String(localized: "run.problem.unresolved.notAFile", table: "Run", bundle: bundle, locale: locale)
        }
    }

    /// VoiceOver's name of a severity ("Error", "Warning", "Note").
    static func severity(_ severity: BuildProblemSeverity, bundle: Bundle = .main, locale: Locale = .current)
        -> String
    {
        switch severity {
        case .error: String(localized: "run.problem.severity.error", table: "Run", bundle: bundle, locale: locale)
        case .warning:
            String(localized: "run.problem.severity.warning", table: "Run", bundle: bundle, locale: locale)
        case .note: String(localized: "run.problem.severity.note", table: "Run", bundle: bundle, locale: locale)
        }
    }

    /// The Run button's help: "Run “build” in a new terminal tab".
    static func runHelp(_ task: ProjectTask, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "run.task.run.help \(task.name)", table: "Run", bundle: bundle, locale: locale)
    }
}
