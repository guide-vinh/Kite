import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`), GITTRUST: the trust sheet, light English and dark Vietnamese, for a
/// repository with hooks only (three buttons) and one with commands too (two buttons); dark Vietnamese also at Extra
/// Large text, where the buttons stack. Invented paths under an invented home, so `~` shows as in the app.
@MainActor
@Suite(.tags(.rendering), .runsRendering, .enabled(if: SnapshotRenderer.isEnabled))
struct RepositoryTrustSnapshotTests {
    typealias Samples = RepositoryTrustSamples
    private static let size = NSSize(width: 720, height: 640)
    private static let variants: [(language: String, size: UITextSize, appearance: String, name: NSAppearance.Name)] = [
        ("en", .medium, "light", .aqua), ("vi", .medium, "dark", .darkAqua), ("vi", .extraLarge, "dark", .darkAqua),
    ]

    @Test(arguments: [("hooks", Samples.hooksOnly, RepositoryTrustAction.commit), ("mixed", Samples.mixed, .stage)])
    func theSheet(name: String, report: RepositoryCodeReport, action: RepositoryTrustAction) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for variant in Self.variants {
            let sheet = RepositoryTrustSheet(
                request: RepositoryTrustRequest(action: action, report: report, origin: Samples.project),
                trust: {}, runWithoutHooks: {}, cancel: {}, home: Samples.home
            )
            .background(Color(nsColor: .windowBackgroundColor))
            .appTheme(TextSizeSnapshotTests.theme(variant.size))
            .environment(\.locale, Locale(identifier: variant.language))
            let window = SnapshotRenderer.window(with: sheet, appearance: variant.name, size: Self.size)
            try await SnapshotRenderer.render(
                window, name: "gittrust-\(name)-\(variant.language)-\(variant.size.rawValue)",
                appearance: variant.appearance, in: directory
            )
            window.close()
        }
    }
}
