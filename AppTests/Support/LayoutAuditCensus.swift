import Foundation

/// Triage output of the layout audit (brief RV1-P3 B): with `KITE_LAYOUT_AUDIT_CENSUS=<file>` (xcodebuild
/// `TEST_RUNNER_KITE_LAYOUT_AUDIT_CENSUS=<file>`), every finding of every audited snapshot is appended to that file,
/// one line each, accepted ones included and marked, instead of being recorded as an issue. Never set by the gate.
///
/// Line: tab-separated `suite, snapshot, kind, role, label, path, measured, limit, detail, exception`: `suite` is the
/// file of the running test (`SnapshotAudit`), `exception` is `accepted` (an
/// entry of `LayoutAuditException.all` matches) or `new`. A walk that reached its limit writes the kind
/// `limit`. Tabs and line breaks inside fields are written as `\t` and `\n`.
enum LayoutAuditCensus {
    /// The environment variable naming the census file.
    static let fileVariable = "KITE_LAYOUT_AUDIT_CENSUS"

    /// The census file, or `nil` when no census is requested.
    static func file(in environment: [String: String] = ProcessInfo.processInfo.environment) -> URL? {
        guard let path = environment[fileVariable], !path.isEmpty else {
            return nil
        }
        return URL(filePath: path, directoryHint: .notDirectory)
    }

    /// The census line of `finding` in `snapshot`.
    static func line(_ finding: LayoutFinding, snapshot: String, suite: String, accepted: Bool) -> String {
        [
            suite, snapshot, finding.kind.rawValue, finding.role, finding.label, finding.path,
            number(finding.measured), number(finding.limit), finding.detail, accepted ? "accepted" : "new",
        ].map(escaped).joined(separator: "\t")
    }

    /// The census line of a walk that stopped at its limit after `elements` elements.
    static func limitLine(snapshot: String, suite: String, elements: Int) -> String {
        [suite, snapshot, "limit", "", "", "", String(elements), "", "walk stopped (LayoutAuditLimits)", "new"]
            .map(escaped).joined(separator: "\t")
    }

    /// Appends `lines` to `file` (created when missing).
    static func append(_ lines: [String], to file: URL) throws {
        guard !lines.isEmpty else {
            return
        }
        let data = Data(lines.map { $0 + "\n" }.joined().utf8)
        if !FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) {
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try data.write(to: file)
            return
        }
        let handle = try FileHandle(forWritingTo: file)
        defer { try? handle.close() } // A failed close after a successful write loses nothing the census needs.
        try handle.seekToEnd()
        try handle.write(contentsOf: data)
    }

    private static func number(_ value: Double) -> String {
        String(format: "%.2f", value)
    }

    private static func escaped(_ field: String) -> String {
        field.replacingOccurrences(of: "\t", with: "\\t").replacingOccurrences(of: "\n", with: "\\n")
    }
}
