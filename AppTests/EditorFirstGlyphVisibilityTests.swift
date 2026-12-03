import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Brief 27 Piece C-F1: the first glyph of line 1 is visible, right of the line-number gutter and inside the editor,
/// in every theme × mode at the default and the minimum window size. The real project window (fakes only) opens three
/// files (after the tree and two terminal tabs, as the window renders do) and goes back to the first: the tab switch
/// that stored a pre-layout scroll origin and hid ~4 characters of every line under the gutter. The terminal tabs'
/// views are real views of each engine (TE-MIG-03).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct EditorFirstGlyphVisibilityTests {
    private static let sources = SnapshotProject.root.appending(
        path: "Packages/CoreKit/Sources",
        directoryHint: .isDirectory
    )
    private static let files = ["WordCounter.swift", "StatusParser.swift"].map {
        sources.appending(path: $0, directoryHint: .notDirectory)
    } + [SnapshotProject.selectedFile]
    private static let sizes = [SnapshotRenderer.windowSize, MinimumWindowHarness.size]

    /// The first glyph's rect and the gutter's and the scroll view's frames, in window coordinates.
    private struct Geometry {
        let glyph: NSRect
        let gutter: NSRect
        let editor: NSRect
    }

    private func geometry(in window: NSWindow) -> Geometry? {
        guard let textView = EditorTopProbe.textView(in: window), let layoutManager = textView.layoutManager,
              let container = textView.textContainer, let scrollView = textView.enclosingScrollView,
              let gutter = scrollView.verticalRulerView, layoutManager.numberOfGlyphs > 0
        else {
            return nil
        }
        let glyph = layoutManager.boundingRect(forGlyphRange: NSRange(location: 0, length: 1), in: container)
            .offsetBy(dx: textView.textContainerOrigin.x, dy: textView.textContainerOrigin.y)
        return Geometry(
            glyph: textView.convert(glyph, to: nil),
            gutter: gutter.convert(gutter.bounds, to: nil),
            editor: scrollView.convert(scrollView.bounds, to: nil)
        )
    }

    private func openFiles(_ project: SnapshotProject, in workspace: WorkspaceViewModel) async {
        for (index, file) in Self.files.enumerated() {
            project.fixture.textFiles.setText(
                EditorSnapshotSample.swiftSource, at: file, fingerprint: FakeTextFileService.fingerprint(Int64(index))
            )
        }
        for file in Self.files {
            await workspace.editorTabs.open(file, mode: .permanent)
        }
        await workspace.editorTabs.open(Self.files[0], mode: .permanent)
    }

    private func check(
        _ theme: ThemeID, engine: TerminalEngineChoice, appearance: NSAppearance.Name, size: NSSize
    ) async throws {
        let infos = Dictionary(uniqueKeysWithValues: Self.files.map {
            ($0, FileInfo(url: $0, isDirectory: false, size: 512, modificationDate: nil))
        })
        let output = SampleTerminalOutput(engine: engine)
        let project = SnapshotProject(
            gitResult: .success(GitStatusFactory.status()),
            sessions: output.sessions(titles: ["claude", "zsh"]),
            extraInfos: infos
        )
        project.fixture.store.set(theme, for: AppSettings.appTheme)
        let workspace = try #require(await project.open())
        let rail = ProjectRailFixture()
        await rail.pollOnce()
        let palette = Palette(theme: theme)
        let content = ProjectWindowContent(viewModel: workspace)
            .environment(\.projectRail, rail.rail)
            .environment(\.palette, palette)
            .tint(palette.accent)
        let window = SnapshotRenderer.window(with: content, appearance: appearance, size: size)
        defer {
            rail.stop()
            window.close()
        }
        await project.expandPackages(in: workspace, nested: true)
        await SnapshotSessions.openTabs(2, in: workspace.terminal)
        await openFiles(project, in: workspace)
        _ = await Poll.until { EditorTopProbe.textView(in: window) != nil }
        _ = try await SnapshotRenderer.capture(window) // Settles, lays out and draws (the pending scroll applies).
        let found = try #require(geometry(in: window), "\(theme) \(engine) \(appearance.rawValue) \(size)")
        let scope = "\(theme) \(engine) \(appearance.rawValue) \(size): glyph \(found.glyph), gutter \(found.gutter)"
        #expect(found.glyph.minX >= found.gutter.maxX, "\(scope)")
        #expect(found.editor.contains(found.glyph), "\(scope), editor \(found.editor)")
        await project.close()
    }

    @Test(arguments: ThemeID.allCases, TerminalEngineChoice.allCases)
    func firstGlyphOfLineOneIsVisible(_ theme: ThemeID, engine: TerminalEngineChoice) async throws {
        for (_, appearance) in SnapshotRenderer.appearances {
            for size in Self.sizes {
                try await check(theme, engine: engine, appearance: appearance, size: size)
            }
        }
    }
}
