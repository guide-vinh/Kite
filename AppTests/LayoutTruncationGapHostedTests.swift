import AppKit
import SwiftUI
import Testing

/// RV1-P7 rule 1 in hosted windows (light and dark): a one-line title clipped at the Extra Large pane-title size
/// (RV1-P6 seed 1b) is found; the same title with room is not.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct LayoutTruncationGapHostedTests {
    nonisolated static let appearances = LayoutAuditHostedTests.appearances
    static let title = "Chưa mở tệp nào"
    /// The pane empty-state title at Extra Large (`TypeRamp.paneTitle` 15 pt × 1.3) and RV1-P6's seeded width.
    static let titleSize = 19.5
    static let titleWidth = 130.0

    private func audit(_ content: some View, _ appearance: String) async throws -> LayoutAudit.Result {
        let window = SnapshotRenderer.window(
            with: content.frame(maxWidth: .infinity, maxHeight: .infinity),
            appearance: LayoutAuditHostedTests.appearance(appearance),
            size: LayoutAuditHostedTests.windowSize
        )
        defer { window.close() }
        let bitmap = try await SnapshotRenderer.capture(window)
        return LayoutAudit.audit(window, bitmap: bitmap)
    }

    @Test(arguments: appearances)
    func clippedOneLineTitleIsTruncated(_ appearance: String) async throws {
        let font = Font.system(size: Self.titleSize)
        let clipped = Text(Self.title).font(font).lineLimit(1).frame(width: Self.titleWidth)
        let result = try await audit(clipped, appearance)
        let kinds = result.findings.filter { $0.label == Self.title }.map(\.kind)
        #expect(kinds == [.truncated], "\(result.findings) in \(result.elements)")
        let roomy = try await audit(Text(Self.title).font(font).lineLimit(1), appearance)
        #expect(roomy.findings.isEmpty, "\(roomy.findings)")
    }
}
