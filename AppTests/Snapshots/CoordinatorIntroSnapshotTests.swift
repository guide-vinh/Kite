import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), HUBINTRO, targeted variants only: the coordinator's introduction in
/// Medium English light and Extra Large Vietnamese dark (`coordinator-intro-<size>-<en|vi>-<light|dark>.png`); the
/// rail's coordinator tile in each state, collapsed and expanded (`coordinator-tile-<light|dark>.png`); the hub
/// window's hint in English light and Vietnamese dark (`coordinator-hint-<en|vi>-<light|dark>.png`). Fakes only; the
/// hub path is under the home folder, so it shows as `~/Documents/Kite Hub`.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct CoordinatorIntroSnapshotTests {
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
    private static let gap: CGFloat = 12
    private static let tileStates: [CoordinatorTileState] = [
        .none, .running, .working(progress: nil), .working(progress: 60), .needsYou,
    ]
    private static let hintWidth: CGFloat = 760

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func introduction() async throws {
        let hub = FileManager.default.homeDirectoryForCurrentUser
            .appending(path: "Documents/Kite Hub", directoryHint: .isDirectory)
        for variant in Self.variants {
            let sheet = CoordinatorIntroSheet(
                request: CoordinatorIntroRequest(window: .welcome, folder: hub), cancel: {}, change: {}, start: {}
            )
            .environment(\.palette, Self.palette)
            .environment(\.uiScale, variant.size.scale)
            .environment(\.locale, Locale(identifier: variant.language))
            .background(Color(nsColor: .windowBackgroundColor))
            try await render(sheet, as: "coordinator-intro-\(variant.size.rawValue)-\(variant.language)", variant)
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func tileStates() async throws {
        for appearance in RenderMatrix(suite: Self.self).appearances() {
            let content = HStack(alignment: .top, spacing: Self.gap) {
                ForEach(Array(Self.tileStates.enumerated()), id: \.offset) { _, state in
                    VStack(alignment: .leading, spacing: Self.gap) {
                        tile(state, isExpanded: false)
                        tile(state, isExpanded: true)
                    }
                }
            }
            .padding(Self.gap)
            .background(Self.palette.shellBackground)
            .environment(\.palette, Self.palette)
            .environment(\.locale, Locale(identifier: "en"))
            let variant = Variant(size: .medium, language: "en", appearance: appearance)
            try await render(content, as: "coordinator-tile", variant)
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func hubHint() async throws {
        for variant in Self.variants {
            let hint = TerminalCoordinatorHintView {}
                .frame(width: Self.hintWidth)
                .environment(\.palette, Self.palette)
                .environment(\.uiScale, variant.size.scale)
                .environment(\.locale, Locale(identifier: variant.language))
                .background(Self.palette.terminalBackground)
            try await render(hint, as: "coordinator-hint-\(variant.language)", variant)
        }
    }

    /// The tile over an introduction whose coordinator tab is in `state`.
    private func tile(_ state: CoordinatorTileState, isExpanded: Bool) -> some View {
        let store = FakeSettingsStore()
        store.set("/hubs/hub", for: AppSettings.aiCoordinatorFolder)
        let intro = CoordinatorIntroViewModel(.init(
            store: store,
            launch: { _, _, _ in false },
            plannedHub: { _ in nil },
            chooseFolder: { nil },
            currentProject: { nil },
            tileState: { _ in state }
        ))
        return ProjectRailCoordinatorTile(isExpanded: isExpanded, errors: nil)
            .environment(\.coordinatorIntro, intro)
            .frame(width: isExpanded ? nil : scaledRailWidth, alignment: .center)
    }

    private var scaledRailWidth: CGFloat {
        UIScale.medium.length(Layout.projectRailFooterButtonSize) + 2 * Self.gap
    }

    private func render(_ content: some View, as file: String, _ variant: Variant) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let fitting = NSHostingView(rootView: content).fittingSize
        let window = SnapshotRenderer.window(with: content, appearance: variant.appearance.appearance, size: fitting)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        try await SnapshotRenderer.render(window, name: file, appearance: variant.appearance.name, in: directory)
        window.close()
    }
}
