import Foundation
import Testing

/// The census lines of the layout audit (brief RV1-P3 B): one tab-separated line per finding, escaped, marked.
struct LayoutAuditCensusTests {
    private let finding = LayoutFinding(
        kind: .truncated, role: "AXStaticText", label: "Tab\there\nnext", path: "Window/Group/Text",
        measured: 212.5, limit: 180, detail: "needs 212 pt, has 180 pt"
    )

    @Test func lineHasEveryFieldEscapedAndMarked() {
        let line = LayoutAuditCensus.line(
            finding,
            snapshot: "s-find-dark",
            suite: "SearchSnapshotTests",
            accepted: false
        )
        let fields = line.components(separatedBy: "\t")
        #expect(fields == [
            "SearchSnapshotTests", "s-find-dark", "truncated", "AXStaticText", "Tab\\there\\nnext", "Window/Group/Text",
            "212.50", "180.00",
            "needs 212 pt, has 180 pt", "new",
        ])
        #expect(LayoutAuditCensus.line(finding, snapshot: "s", suite: "x", accepted: true).hasSuffix("\taccepted"))
        #expect(LayoutAuditCensus.limitLine(snapshot: "s", suite: "x", elements: 5000).hasPrefix("x\ts\tlimit\t"))
    }

    @Test func fileComesFromTheEnvironment() {
        #expect(LayoutAuditCensus.file(in: [:]) == nil)
        #expect(LayoutAuditCensus.file(in: ["KITE_LAYOUT_AUDIT_CENSUS": ""]) == nil)
        #expect(LayoutAuditCensus.file(in: ["KITE_LAYOUT_AUDIT_CENSUS": "scratch/census.tsv"])?.lastPathComponent
            == "census.tsv")
    }

    @Test func appendCreatesThenAppends() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "kite-census-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) } // Test cleanup; a leftover temp folder is harmless.
        let file = folder.appending(path: "census.tsv")
        try LayoutAuditCensus.append(["one"], to: file)
        try LayoutAuditCensus.append([], to: file)
        try LayoutAuditCensus.append(["two", "three"], to: file)
        #expect(try String(contentsOf: file, encoding: .utf8) == "one\ntwo\nthree\n")
    }
}
