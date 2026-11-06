import CoreKit
import FileSystemKit
import Foundation
@testable import Kite

/// A real temporary project folder for the search renders: a few Swift sources with "View" in their names and text,
/// searched by the REAL Quick Open index (folder walk) and the REAL folder searcher. The tree listing is a fake of
/// the folder's top level. Small caps make the notices visible: 3 matching lines per file, 8 per search.
@MainActor
struct SearchSnapshotProject {
    static let perFileCap = 3
    static let resultLimit = 8
    private static let loggerFactory = LoggerFactory(subsystem: "kite.tests")

    /// Relative path → contents.
    private static let files: [String: String] = [
        "App/Views/SidebarView.swift": """
        struct SidebarView: View {
            var body: some View {
                FileTreeView()
            }
        }
        """,
        "App/Views/WorkspaceView.swift": """
        /// The workspace: SidebarView | main area.
        struct WorkspaceView: View {
            let viewModel: WorkspaceViewModel
            var body: some View { SidebarView() }
        }
        """,
        "App/Views/ViewOptionsMenu.swift": "struct ViewOptionsMenu: View {}\n",
        "App/ViewModels/WorkspaceViewModel.swift": "final class WorkspaceViewModel {}\n",
        "App/ViewModels/FileTreeViewModel.swift": "final class FileTreeViewModel {}\n",
        "Packages/EditorKit/Sources/EditorKit/CodeEditorView.swift": """
        public struct CodeEditorView: NSViewRepresentable {
            public func makeNSView(context: Context) -> NSScrollView { NSScrollView() }
        }
        """,
        "docs/review.md": "# Review notes\n",
        "README.md": "# Kite\n",
    ]

    let root: URL
    let fixture: WorkspaceFixture

    init() throws {
        let base = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
        // A fixed folder name inside a unique parent: the name shows in the sidebar header and the window title, so
        // a random name made the renders differ from run to run (brief 28 round C).
        root = base.appending(path: UUID().uuidString, directoryHint: .isDirectory)
            .appending(path: "KiteSearchRender", directoryHint: .isDirectory)
        for (path, contents) in Self.files {
            let url = root.appending(path: path, directoryHint: .notDirectory)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try Data(contents.utf8).write(to: url)
        }
        let walk = FileManagerProjectEnumerator(loggerFactory: Self.loggerFactory)
        let loggerFactory = Self.loggerFactory
        let search = SearchServices(
            folderSearch: FileManagerContentSearcher(loggerFactory: loggerFactory, maxMatchesPerFile: Self.perFileCap),
            findResultLimit: Self.resultLimit
        ) { _ in
            ProjectFileIndex(gitEnumerator: nil, walkEnumerator: walk, loggerFactory: loggerFactory)
        }
        fixture = WorkspaceFixture(
            fileIcons: WorkspaceFileIconProvider(), search: search,
            textFileService: FileManagerTextFileService(loggerFactory: loggerFactory) // The preview reads real files.
        )
    }

    /// Fills the fake tree with the folder's top level and returns a workspace over it (`searchEverywhere`: the
    /// fixture's fake menu unless given).
    func makeWorkspace(searchEverywhere: SearchEverywhereContext? = nil) async -> WorkspaceViewModel {
        await fixture.lister.setChildren([
            FileNodeFactory.folder("App", in: root),
            FileNodeFactory.folder("docs", in: root),
            FileNodeFactory.folder("Packages", in: root),
            FileNodeFactory.file("README.md", in: root),
        ], of: root)
        return fixture.makeWorkspace(project: root, searchEverywhere: searchEverywhere)
    }

    func remove() {
        // `try?`: a leftover temporary folder is harmless and must not fail the render.
        try? FileManager.default.removeItem(at: root.deletingLastPathComponent())
    }
}
