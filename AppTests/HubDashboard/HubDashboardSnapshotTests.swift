import AppKit
@testable import Kite
import SwiftUI
import Testing

/// HUBV2, opt-in renders (`KITE_SNAPSHOT_DIR`), targeted variants only: the Coordinator dashboard beside a stand-in for
/// the hub's terminal (the real `HubDashboardHost`, panel, rows and cards) in English light and Vietnamese dark
/// (`hubv2-panel-<en|vi>-<light|dark>.png`), and a window too narrow for it, with its strip
/// (`hubv2-narrow-en-light.png`). Fakes only.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct HubDashboardSnapshotTests {
    private struct Variant {
        let language: String
        let appearance: RenderMatrix.Appearance
    }

    private static let variants = [
        Variant(language: "en", appearance: ("light", .aqua)),
        Variant(language: "vi", appearance: ("dark", .darkAqua)),
    ]
    private static let palette = Palette(theme: .kiteSky)
    private static let windowSize = NSSize(width: 1180, height: 760)
    private static let narrowSize = NSSize(width: 760, height: 560)

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func panel() async throws {
        for variant in Self.variants {
            try await render("hubv2-panel-\(variant.language)", variant, size: Self.windowSize)
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func narrowWindow() async throws {
        try await render("hubv2-narrow-en", Self.variants[0], size: Self.narrowSize)
    }

    private func render(_ file: String, _ variant: Variant, size: NSSize) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let dashboard = HubDashboardRenderFixture.dashboard()
        let view = HubDashboardHost(project: HubDashboardRenderFixture.hub) {
            HubDashboardTerminalStandIn()
                .padding(Layout.panelGutter)
        }
        .background(Self.palette.shellBackground)
        .environment(\.hubDashboard, dashboard)
        .environment(\.palette, Self.palette)
        .environment(\.uiScale, UITextSize.medium.scale)
        .environment(\.locale, Locale(identifier: variant.language))
        let window = SnapshotRenderer.window(with: view, appearance: variant.appearance.appearance, size: size)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        try await SnapshotRenderer.render(window, name: file, appearance: variant.appearance.name, in: directory)
        window.close()
    }
}

/// The hub's terminal in the renders: its surface only (the dashboard is the subject).
private struct HubDashboardTerminalStandIn: View {
    @Environment(\.palette) private var palette

    var body: some View {
        RoundedRectangle(cornerRadius: Layout.Radius.panel, style: .continuous)
            .fill(palette.terminalBackground)
    }
}
