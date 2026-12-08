import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The real project window (`ProjectWindowContent`, fakes only) at the default size with Swift files open in the
/// editor (`files`, the last one active; each holds `EditorSnapshotSample`) and the tool windows' shown state stored
/// before the project opens. Frames are in window coordinates.
@MainActor
struct ToolWindowsWindow {
    static let swiftFile = SnapshotProject.root.appending(path: "Sample.swift", directoryHint: .notDirectory)
    /// Enough files to overflow the editor tab strip of the minimum window.
    static let manyFiles = (1 ... 8).map {
        SnapshotProject.root.appending(path: "Sample\($0).swift", directoryHint: .notDirectory)
    }

    let project: SnapshotProject
    let workspace: WorkspaceViewModel
    let window: NSWindow

    static func make(
        sidebarVisible: Bool,
        terminalVisible: Bool,
        appearance: NSAppearance.Name = .aqua,
        windowSize: NSSize = SnapshotRenderer.windowSize,
        sessions: [FakeTerminalSession] = SnapshotSessions.threeTabs(),
        gitStatus: GitRepositoryStatus = GitStatusFactory.status(root: SnapshotProject.root),
        files: [URL] = [swiftFile],
        wrap: (ProjectWindowContent) -> AnyView = { AnyView($0) }
    ) async throws -> ToolWindowsWindow {
        let size = Int64(EditorSnapshotSample.swiftSource.utf8.count)
        let project = SnapshotProject(
            gitResult: .success(gitStatus),
            sessions: sessions,
            extraInfos: Dictionary(uniqueKeysWithValues: files.map {
                ($0, FileInfo(url: $0, isDirectory: false, size: size, modificationDate: nil))
            })
        )
        project.fixture.store.set(sidebarVisible, for: AppSettings.sidebarVisible)
        project.fixture.store.set(terminalVisible, for: AppSettings.terminalVisible)
        for file in files {
            project.fixture.textFiles.setText(
                EditorSnapshotSample.swiftSource, at: file, fingerprint: FakeTextFileService.fingerprint(1)
            )
        }
        let workspace = try #require(await project.open())
        let window = SnapshotRenderer.window(
            with: wrap(ProjectWindowContent(viewModel: workspace)),
            appearance: appearance,
            size: windowSize
        )
        for file in files {
            await workspace.editorTabs.open(file, mode: .permanent)
        }
        return ToolWindowsWindow(project: project, workspace: workspace, window: window)
    }

    /// Splits the editor area with half of the open tabs in each pane.
    func splitTabsInHalf() async {
        let ids = workspace.editorTabs.tabs.map(\.id)
        for id in ids.suffix(ids.count / 2) {
            await workspace.moveEditorTabToOtherPane(id)?.value
        }
    }

    func close() async {
        await project.close()
        window.close()
    }

    /// The window's content bounds (the whole window: the content runs under the title bar).
    var contentBounds: NSRect {
        guard let contentView = window.contentView else {
            return .zero
        }
        return contentView.convert(contentView.bounds, to: nil)
    }

    /// Height of the traffic-light row (the main column's top row: the editor tab strip).
    var topRowHeight: CGFloat {
        contentBounds.height - window.contentLayoutRect.height
    }

    /// The editor's scroll view (the text view's enclosing one), once the editor is on screen.
    func editorFrame() -> NSRect? {
        window.layoutIfNeeded()
        guard let contentView = window.contentView,
              let textView = HostedEditor.firstTextView(in: contentView),
              let scrollView = textView.enclosingScrollView,
              !scrollView.isHiddenOrHasHiddenAncestor
        else {
            return nil
        }
        return scrollView.convert(scrollView.bounds, to: nil)
    }
}
