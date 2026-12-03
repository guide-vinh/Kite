import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), TERMS, targeted variants only: the Terms & Conditions as the launch
/// dialog (Quit Kite, Accept) and as Kite → Terms & Conditions…'s read-only window (Close), in Medium English light and
/// Extra Large Vietnamese dark (`terms-<launch|readonly>-<size>-<en|vi>-<light|dark>.png`).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TermsSnapshotTests {
    private struct Variant {
        let size: UITextSize
        let language: String
        let appearance: RenderMatrix.Appearance
    }

    private static let variants = [
        Variant(size: .medium, language: "en", appearance: ("light", .aqua)),
        Variant(size: .extraLarge, language: "vi", appearance: ("dark", .darkAqua)),
    ]
    private static let palette = Palette(theme: .kiteSky)

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func dialogs() async throws {
        for variant in Self.variants {
            let name = "\(variant.size.rawValue)-\(variant.language)"
            try await render(TermsDialog(mode: .launch(accept: {}, quit: {})), as: "terms-launch-\(name)", variant)
            try await render(TermsDialog(mode: .readOnly(close: {})), as: "terms-readonly-\(name)", variant)
        }
    }

    private func render(_ dialog: TermsDialog, as file: String, _ variant: Variant) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let content = dialog
            .environment(\.palette, Self.palette)
            .environment(\.uiScale, variant.size.scale)
            .environment(\.locale, Locale(identifier: variant.language))
            .environment(\.controlActiveState, .key) // As in the key window of the active app (LIVE018).
            .background(Color(nsColor: .windowBackgroundColor))
        let fitting = NSHostingView(rootView: content).fittingSize
        let window = SnapshotRenderer.window(with: content, appearance: variant.appearance.appearance, size: fitting)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        try await SnapshotRenderer.render(window, name: file, appearance: variant.appearance.name, in: directory)
        window.close()
    }
}
