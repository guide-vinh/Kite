import AppKit
import Testing

/// The layout audit of every snapshot capture (brief RV1-P3 B): `SnapshotRenderer.capture` calls `run` with the
/// window it captured and the bitmap, named by the snapshot. Records one issue per finding no exception accepts
/// (`LayoutAudit.expectNoFindings`), or, with a census file (`LayoutAuditCensus`), appends every finding to it instead.
@MainActor
enum SnapshotAudit {
    /// The environment variable that turns the audit off when set to `0` (a quick local `make test`; the gate never
    /// sets it). On by default, in `make test` and in renders.
    nonisolated static let switchVariable = "KITE_LAYOUT_AUDIT"

    /// The audit runs (the variable is not `0`).
    nonisolated static var isOn: Bool {
        ProcessInfo.processInfo.environment[switchVariable] != "0"
    }

    /// Audits `window`, captured as `bitmap`, as the snapshot `name`.
    static func run(
        _ window: NSWindow,
        bitmap: NSBitmapImageRep?,
        snapshot name: String,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        guard isOn else {
            return
        }
        guard let census = LayoutAuditCensus.file() else {
            LayoutAudit.expectNoFindings(in: window, bitmap: bitmap, snapshot: name, sourceLocation: sourceLocation)
            return
        }
        let result = LayoutAudit.audit(window, bitmap: bitmap)
        let suite = Test.current.map { ($0.sourceLocation.fileName as NSString).deletingPathExtension } ?? ""
        var lines = result.findings.map { finding in
            let accepted = LayoutAuditException.all.contains { $0.matches(finding, snapshot: name) }
            return LayoutAuditCensus.line(finding, snapshot: name, suite: suite, accepted: accepted)
        }
        if result.reachedLimit {
            lines.append(LayoutAuditCensus.limitLine(snapshot: name, suite: suite, elements: result.elements.count))
        }
        do {
            try LayoutAuditCensus.append(lines, to: census)
        } catch {
            Issue.record("\(name): the layout census could not be written: \(error)", sourceLocation: sourceLocation)
        }
    }
}
