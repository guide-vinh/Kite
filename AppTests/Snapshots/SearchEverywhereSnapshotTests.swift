import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `k-se-*`), English, the hosted app's JetBrains preset, Kite Sky
/// light and dark: Search Everywhere over a real temporary project searched by the real index, with the actions of the
/// hosted app's real main menu (the app's own provider): the All tab with "view" typed (files, actions and settings
/// under their headers) and the Actions tab with "find" typed (rows with their shortcuts). The test host has no key
/// project window, so the project-window actions are disabled (dimmed) here.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct SearchEverywhereSnapshotTests {
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func allTab() async throws {
        try await render("k-se-all") { workspace in
            workspace.showSearchEverywhere(.all)
            workspace.searchEverywhere.query = "view"
            await workspace.quickOpen.searchTask?.value
            #expect(workspace.searchEverywhere.sections.map(\.kind) == [.files, .actions, .settings])
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func actionsTab() async throws {
        try await render("k-se-actions") { workspace in
            workspace.showSearchEverywhere(.actions)
            workspace.searchEverywhere.query = "find"
            let actions = workspace.searchEverywhere.items
            #expect(actions.count >= 4)
            #expect(actions.allSatisfy { $0.kind == .actions })
        }
    }

    private func render(_ name: String, prepare: (WorkspaceViewModel) async throws -> Void) async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        #expect(try await MainMenuProbe.appKeymap().preset == .jetBrains)
        let context = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        ).searchEverywhere
        for theme in RenderMatrix(suite: Self.self).themes([.kiteSky, .highContrast]) {
            try await render(name, theme: theme, context: context, in: directory, prepare: prepare)
        }
    }

    /// Kite Sky renders as `<name>-<light|dark>`; another theme (piece E3: High Contrast) as `<name>-<theme>-…`.
    private func render(
        _ name: String,
        theme: ThemeID,
        context: SearchEverywhereContext,
        in directory: URL,
        prepare: (WorkspaceViewModel) async throws -> Void
    ) async throws {
        let palette = Palette(theme: theme)
        let file = theme == .kiteSky ? name : "\(name)-\(theme.rawValue)"
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let project = try SearchSnapshotProject()
            defer { project.remove() }
            let workspace = await project.makeWorkspace(searchEverywhere: context)
            let window = SnapshotRenderer.window(
                with: ProjectWindowContent(viewModel: workspace).environment(\.palette, palette).tint(palette.accent),
                appearance: appearance
            )
            #expect(await Poll.until { workspace.fileIndex.isReady })
            try await prepare(workspace)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            try await SnapshotRenderer.render(window, name: file, appearance: appearanceName, in: directory)
            workspace.close()
            window.close()
        }
    }
}
