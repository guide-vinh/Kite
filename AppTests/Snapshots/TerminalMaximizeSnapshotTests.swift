import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), brief 42 A: the real project window (`ProjectWindowContent`, fakes
/// only) of the neutral project "lumen-notes" with the project rail, one editor tab open and two terminal tabs, normal
/// and with the terminal maximized, light and dark, Medium and Extra Large text, English and Vietnamese, at the
/// window's minimum width and 1600 pt wide: `max-<normal|maximized>-<min|1600>-<size>-<en|vi>-<light|dark>.png`.
/// The language reaches the views as the other suites set it (`\.locale`). Kite Sky.
@MainActor
struct TerminalMaximizeSnapshotTests {
    static let root = URL(filePath: "/Developer/lumen-notes", directoryHint: .isDirectory)
    static let file = root.appending(path: "NoteIndex.swift", directoryHint: .notDirectory)
    /// The wide window (brief 42 A: "a wide window (e.g. 1600 pt)").
    static let wideWidth: CGFloat = 1600
    static let sizes: [UITextSize] = [.medium, .extraLarge]
    static let languages = ["en", "vi"]

    enum Width: String, CaseIterable, Sendable {
        case minimum = "min"
        case wide = "1600"
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: [false, true], Width.allCases)
    func projectWindow(maximized: Bool, width: Width) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for size in Self.sizes {
            for language in Self.languages {
                for (appearanceName, appearance) in SnapshotRenderer.appearances {
                    let state = maximized ? "maximized" : "normal"
                    let name = "max-\(state)-\(width.rawValue)-\(size.rawValue)-\(language)"
                    try await render(
                        name: name, maximized: maximized, width: width, size: size, language: language,
                        appearance: (appearanceName, appearance), in: directory
                    )
                }
            }
        }
    }

    private func render(
        name: String, maximized: Bool, width: Width, size: UITextSize, language: String,
        appearance: (name: String, value: NSAppearance.Name), in directory: URL
    ) async throws {
        let info = FileInfo(url: Self.file, isDirectory: false, size: 2048, modificationDate: nil)
        let fixture = WorkspaceFixture(
            gitResult: .success(GitStatusFactory.status(root: Self.root)),
            fileInfo: FakeFileInfoProvider(infos: [Self.file: info])
        )
        fixture.sessionProvider.queued = ["zsh — lumen-notes", "zsh — server"].map { FakeTerminalSession(title: $0) }
        fixture.textFiles.setText(
            EditorSnapshotSample.swiftSource, at: Self.file, fingerprint: FakeTextFileService.fingerprint(1)
        )
        await fixture.lister.setChildren([
            FileNodeFactory.folder("Sources", in: Self.root),
            FileNodeFactory.folder("Tests", in: Self.root),
            FileNodeFactory.file(Self.file.lastPathComponent, in: Self.root),
            FileNodeFactory.file("Package.swift", in: Self.root),
            FileNodeFactory.file("README.md", in: Self.root),
        ], of: Self.root)
        let workspace = fixture.makeWorkspace(project: Self.root)
        let rail = ProjectRailFixture(current: workspace.project.url, projectCount: 2)
        let content = ProjectWindowContent(viewModel: workspace)
            .environment(\.projectRail, rail.rail)
            .environment(\.locale, Locale(identifier: language))
            .appTheme(TextSizeSnapshotTests.theme(size))
        let windowWidth = width == .wide ? Self.wideWidth : rail.rail.windowMinWidth(at: size.scale)
        let window = SnapshotRenderer.window(
            with: content, appearance: appearance.value,
            size: NSSize(width: windowWidth, height: Layout.windowDefaultHeight)
        )
        await workspace.editorTabs.open(Self.file, mode: .permanent)
        await SnapshotSessions.openTabs(2, in: workspace.terminal)
        if maximized {
            workspace.toggleTerminalMaximized()
            #expect(workspace.toolWindows.isTerminalMaximized)
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        try await SnapshotRenderer.render(window, name: name, appearance: appearance.name, in: directory)
        rail.stop()
        workspace.close()
        window.close()
    }
}
