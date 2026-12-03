import AppKit
import CoreKit
@testable import Kite
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`, files `f12-*`) for brief 31 F12: the real workspace with no file open, Medium
/// and Extra Large, light and dark, at the default window, started at the minimum window, resized down to the minimum
/// from the default one, and at the minimum under an error banner. Each render comes with a text dump of the panel's
/// frame and the gaps around its ink.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct EditorEmptyStateSnapshotTests {
    private enum Path: String, CaseIterable {
        case standard
        case startedAtMinimum = "minimum-started"
        case resizedToMinimum = "minimum-resized"
        case minimumUnderBanner = "minimum-banner"
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func rendersEveryPath() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let sizes: [UITextSize] = [.medium, .extraLarge]
        let matrix = RenderMatrix(suite: Self.self)
        for path in Path.allCases {
            for textSize in matrix.sizes(sizes) {
                for (name, appearance) in matrix.with(size: textSize, in: sizes).appearances() {
                    try await render(path, textSize, name, appearance, in: directory)
                }
            }
        }
    }

    private func render(
        _ path: Path, _ textSize: UITextSize, _ name: String, _ appearance: NSAppearance.Name, in directory: URL
    ) async throws {
        let hosted = try await EmptyStateWindow.make(textSize: textSize, appearance: appearance) { rail in
            path == .standard || path == .resizedToMinimum
                ? SnapshotRenderer.windowSize : EmptyStateWindow.minimumSize(textSize, rail: rail)
        }
        if path == .resizedToMinimum {
            try await hosted.resize(to: EmptyStateWindow.minimumSize(textSize, rail: hosted.rail))
        }
        if path == .minimumUnderBanner {
            hosted.workspace.errors.report(SnapshotProject.watchFailure)
        }
        let file = "f12-\(path.rawValue)-\(textSize.rawValue)"
        try await SnapshotRenderer.render(hosted.window, name: file, appearance: name, in: directory)
        let gaps = hosted.inkGaps()
        let lines = [
            "pane \(hosted.paneFrame)",
            "gaps top \(gaps?.top ?? -1) bottom \(gaps?.bottom ?? -1)",
            "gaps left \(gaps?.left ?? -1) right \(gaps?.right ?? -1)",
        ]
        try lines.joined(separator: "\n").write(
            to: directory.appending(path: "\(file)-\(name).txt"), atomically: true, encoding: .utf8
        )
        await hosted.close()
    }
}
