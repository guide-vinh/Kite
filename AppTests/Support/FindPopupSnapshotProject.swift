import CoreKit
import FileSystemKit
import Foundation
@testable import Kite

/// A real temporary project for the Find in Files popup renders: Swift sources that use `viewModel` (with comments,
/// strings and numbers, so the preview shows the syntax colours), a test file the exclude glob drops and a README
/// the include glob drops. Searched by the REAL folder searcher with the app's limits; the preview reads through the
/// REAL text file service. The tree listing is a fake of the folder's top level.
@MainActor
struct FindPopupSnapshotProject {
    private static let loggerFactory = LoggerFactory(subsystem: "kite.tests")

    /// Relative path → contents.
    private static let files: [String: String] = [
        "App/Views/SidebarView.swift": """
        import SwiftUI

        /// The project sidebar: the file tree, then the git changes.
        struct SidebarView: View {
            let viewModel: WorkspaceViewModel
            @State private var isExpanded = true

            var body: some View {
                VStack(spacing: 0) {
                    // The tree takes the room the changes leave.
                    FileTreeView(viewModel: viewModel.tree)
                    GitPanelView(viewModel: viewModel.git)
                }
                .frame(minWidth: 190)
                .help("Project files")
            }
        }
        """,
        "App/Views/WorkspaceView.swift": """
        import SwiftUI

        /// The workspace: the sidebar, the editor and the terminal.
        struct WorkspaceView: View {
            let viewModel: WorkspaceViewModel

            var body: some View {
                HSplitView {
                    SidebarView(viewModel: viewModel)
                    EditorPane(viewModel: viewModel.editorTabs, limit: 20)
                }
            }
        }

        extension WorkspaceView {
            /// The sidebar's width when the window opens.
            static let sidebarWidth = 240.0
            /// The editor's width when the window opens.
            static let editorWidth = 720.0
        }
        """,
        "App/ViewModels/WorkspaceViewModel.swift": """
        import Observation

        /// One project window's state.
        @MainActor
        @Observable
        final class WorkspaceViewModel {
            let tree: FileTreeViewModel
            let git: GitPanelViewModel
            /* The tabs keep their order across launches. */
            let editorTabs: EditorTabsViewModel

            init(tree: FileTreeViewModel, git: GitPanelViewModel) {
                self.tree = tree
                self.git = git
                editorTabs = EditorTabsViewModel(limit: 20)
            }

            /// A window for previews: every child viewModel over sample data.
            static func preview() -> WorkspaceViewModel {
                let viewModel = WorkspaceViewModel(tree: .sample, git: .sample)
                return viewModel
            }
        }
        """,
        "App/Views/EditorPane.swift": """
        import SwiftUI

        struct EditorPane: View {
            let viewModel: EditorTabsViewModel
            let limit: Int

            var body: some View {
                if viewModel.tabs.isEmpty {
                    // Shown when no tab is open.
                    Text("No file open")
                        .foregroundStyle(.secondary)
                }
            }
        }
        """,
        "AppTests/SidebarViewTests.swift": "// let viewModel = WorkspaceViewModel(); excluded by the glob\n",
        "README.md": "# Demo\n\nThe viewModel of each window lives in App/ViewModels.\n",
    ]

    let root: URL
    let fixture: WorkspaceFixture

    init() throws {
        let base = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
        // A fixed folder name inside a unique parent: the name shows in the sidebar header and the window title, so
        // a random name made the renders differ from run to run (brief 28 round C).
        root = base.appending(path: UUID().uuidString, directoryHint: .isDirectory)
            .appending(path: "KiteFindPopupRender", directoryHint: .isDirectory)
        for (path, contents) in Self.files {
            let url = root.appending(path: path, directoryHint: .notDirectory)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try Data(contents.utf8).write(to: url)
        }
        let walk = FileManagerProjectEnumerator(loggerFactory: Self.loggerFactory)
        let loggerFactory = Self.loggerFactory
        let search = SearchServices(folderSearch: FileManagerContentSearcher(loggerFactory: loggerFactory)) { _ in
            ProjectFileIndex(gitEnumerator: nil, walkEnumerator: walk, loggerFactory: loggerFactory)
        }
        fixture = WorkspaceFixture(
            fileIcons: WorkspaceFileIconProvider(), search: search,
            textFileService: FileManagerTextFileService(loggerFactory: loggerFactory) // The preview reads real files.
        )
    }

    /// Fills the fake tree with the folder's top level and returns a workspace over it.
    func makeWorkspace() async -> WorkspaceViewModel {
        await fixture.lister.setChildren([
            FileNodeFactory.folder("App", in: root),
            FileNodeFactory.folder("AppTests", in: root),
            FileNodeFactory.file("README.md", in: root),
        ], of: root)
        return fixture.makeWorkspace(project: root)
    }

    func remove() {
        // `try?`: a leftover temporary folder is harmless and must not fail the render.
        try? FileManager.default.removeItem(at: root.deletingLastPathComponent())
    }
}
