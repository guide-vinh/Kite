import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `s-quickopen-*` and `s-find-*`) from a real temporary project
/// searched by the real index and folder searcher: Quick Open with "view" typed (files and folders, matched characters
/// highlighted) and Find in Files with "View" and Match Case on (the popup since step 25 round C2: grouped results, a
/// per-file cap notice and the "Showing first 8 results" notice).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct SearchSnapshotTests {
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func quickOpenWithResults() async throws {
        try await render("s-quickopen") { workspace in
            workspace.showSearchEverywhere(.files) // Go to File (step 25 round C).
            workspace.searchEverywhere.query = "view"
            #expect(workspace.quickOpen.query == "view")
            await workspace.quickOpen.searchTask?.value
            #expect(workspace.quickOpen.rows.count >= 5)
            #expect(workspace.quickOpen.rows.contains { $0.isDirectory })
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func findInFilesWithGroupedResults() async throws {
        try await render("s-find") { workspace in
            workspace.showFindInFiles()
            workspace.findInFiles.isCaseSensitive = true
            workspace.findInFiles.query = "View"
            await workspace.findInFiles.searchNow().value
            #expect(workspace.findInFiles.groups.count >= 2)
            #expect(workspace.findInFiles.isTruncated)
            #expect(workspace.findInFiles.groups.contains { $0.isCapped })
        }
    }

    /// An invalid regular expression: the inline error in SunText under the query field (`s-find-regex-error-*`).
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func findInFilesWithAnInvalidPattern() async throws {
        try await render("s-find-regex-error") { workspace in
            workspace.showFindInFiles()
            workspace.findInFiles.isRegex = true
            workspace.findInFiles.query = "("
            await workspace.findInFiles.searchNow().value
            #expect(workspace.findInFiles.patternError != nil)
        }
    }

    /// The navigator (Files, Changes and its badge) at the narrowest sidebar with Changes selected and Vietnamese
    /// labels: nothing is truncated (`s-sidebar-min-*`).
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func sidebarSegmentsAtTheNarrowestSidebar() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        let palette = Palette(theme: .kiteSky)
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let picker = SidebarNavigatorView(selection: .constant(.changes), changedFileCount: 99)
                .environment(\.locale, Locale(identifier: "vi"))
            let window = SnapshotRenderer.window(
                with: picker.environment(\.palette, palette).background(palette.contentBackground),
                appearance: appearance,
                size: NSSize(width: Layout.sidebarMinWidth, height: 44)
            )
            try await SnapshotRenderer.render(window, name: "s-sidebar-min", appearance: appearanceName, in: directory)
            window.close()
        }
    }

    private func render(_ name: String, prepare: (WorkspaceViewModel) async throws -> Void) async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        let palette = Palette(theme: .kiteSky)
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let project = try SearchSnapshotProject()
            defer { project.remove() }
            let workspace = await project.makeWorkspace()
            let window = SnapshotRenderer.window(
                with: ProjectWindowContent(viewModel: workspace).environment(\.palette, palette).tint(palette.accent),
                appearance: appearance
            )
            #expect(await Poll.until { workspace.fileIndex.isReady })
            try await prepare(workspace)
            try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
            workspace.close()
            window.close()
        }
    }
}
