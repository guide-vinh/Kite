import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `k-fif-popup-*`), English, the hosted app's JetBrains preset,
/// Kite Sky light and dark: the Find in Files popup, opened the way ⇧⌘F opens it (`showFindInFiles`, shown by
/// `ProjectWindowContent`, step 25 round C2b), over a project window of a real temporary project, searched by the real
/// folder searcher, previewed by the workspace's preview through the real text file service. "viewModel" with Match
/// Case on, the include / exclude globs shown and filled, the selection moved to the second file's second line, at a
/// typical window size (1400 × 900) and at the minimum window size.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct FindInFilesPopupSnapshotTests {
    private static let typicalSize = NSSize(width: 1400, height: 900)
    private static let minimumSize = NSSize(width: Layout.windowMinWidth.base, height: Layout.windowMinHeight.base)

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func popupAtATypicalWindowSize() async throws {
        try await render("k-fif-popup", size: Self.typicalSize)
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func popupAtTheMinimumWindowSize() async throws {
        try await render("k-fif-popup-min", size: Self.minimumSize)
    }

    private func render(_ name: String, size: NSSize) async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        #expect(try await MainMenuProbe.appKeymap().preset == .jetBrains)
        for theme in RenderMatrix(suite: Self.self).themes([.kiteSky, .highContrast]) {
            try await render(name, size: size, theme: theme, in: directory)
        }
    }

    /// Kite Sky renders as `<name>-<light|dark>`; another theme (piece E3: High Contrast) as `<name>-<theme>-…`.
    private func render(_ name: String, size: NSSize, theme: ThemeID, in directory: URL) async throws {
        let palette = Palette(theme: theme)
        let file = theme == .kiteSky ? name : "\(name)-\(theme.rawValue)"
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let project = try FindPopupSnapshotProject()
            defer { project.remove() }
            let workspace = await project.makeWorkspace()
            let find = workspace.findInFiles
            let preview = workspace.findPopup.preview
            #expect(workspace.findPreviewStyle.tabWidth == Layout.editorDefaultTabWidth)
            let window = SnapshotRenderer.window(
                with: ProjectWindowContent(viewModel: workspace).environment(\.palette, palette).tint(palette.accent),
                appearance: appearance, size: size
            )
            workspace.showFindInFiles() // The ⇧⌘F / ⌘3 path.
            #expect(workspace.findPopup.isPresented)
            try await search(find)
            #expect(await Poll.until { Self.previewsTheSelection(preview) }, "\(preview.state)")
            try await SnapshotRenderer.render(window, name: file, appearance: appearanceName, in: directory)
            workspace.close()
            window.close()
        }
    }

    /// The preview shows the selected line: WorkspaceView.swift, line 9.
    private static func previewsTheSelection(_ preview: FindPreviewViewModel) -> Bool {
        guard case let .excerpt(excerpt) = preview.state else {
            return false
        }
        return excerpt.relativePath == "App/Views/WorkspaceView.swift" && excerpt.matchLine == 9
    }

    /// "viewModel", Match Case, `*.swift` but not `*Tests.swift`: 11 lines in 4 files; selects the 5th line (the
    /// second file's second line).
    private func search(_ find: FindInFilesViewModel) async throws {
        find.isCaseSensitive = true
        find.showsFilters = true
        find.includeText = "*.swift"
        find.excludeText = "*Tests.swift"
        find.query = "viewModel"
        await find.searchNow().value
        #expect(find.groups.count == 4)
        #expect(find.matchCount == 11)
        #expect(!find.groups.contains { $0.relativePath.hasSuffix("Tests.swift") || $0.name == "README.md" })
        find.moveSelection(by: 4)
        #expect(find.selectedLine == FindResultSelection.lines(in: find.groups)[4])
    }
}
