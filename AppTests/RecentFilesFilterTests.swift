import AppKit
import CoreKit
import Foundation
@testable import Kite
import Testing

/// Recent Files in the Quick Open card: the pure filter (`RecentFilesFilter`) and `QuickOpenViewModel`'s Recent Files
/// mode (open tabs in recent order, fuzzy filtering, opening a row, messages).
@MainActor
struct RecentFilesFilterTests {
    private static let root = URL(filePath: "/project", directoryHint: .isDirectory)

    private static func file(_ path: String) -> URL {
        root.appending(path: path, directoryHint: .notDirectory)
    }

    private static let files = [file("src/b.swift"), file("README.md"), file("src/app/main.swift")]

    @Test func emptyQueryKeepsTheRecentOrder() {
        let rows = RecentFilesFilter.rows(files: Self.files, query: " ", root: Self.root, limit: 2)
        #expect(rows.map(\.relativePath) == ["src/b.swift", "README.md"], "limited")
        #expect(rows.flatMap(\.nameHighlights).isEmpty)
    }

    @Test func queryFiltersFuzzilyWithHighlights() {
        let rows = RecentFilesFilter.rows(files: Self.files, query: "main", root: Self.root, limit: 10)
        #expect(rows.map(\.relativePath) == ["src/app/main.swift"])
        #expect(rows.first?.nameHighlights == [0 ..< 4])
        #expect(rows.first?.url == Self.file("src/app/main.swift"))
        #expect(RecentFilesFilter.rows(files: Self.files, query: "zzz", root: Self.root, limit: 10).isEmpty)
    }

    @Test func aFileOutsideTheProjectMatchesByItsPathAndKeepsItsURL() {
        let outside = URL(filePath: "/elsewhere/notes.txt", directoryHint: .notDirectory)
        let rows = RecentFilesFilter.rows(files: [outside], query: "notes", root: Self.root, limit: 10)
        #expect(rows.map(\.url) == [outside])
        #expect(rows.first?.name == "notes.txt")
    }

    @Test func equalScoresKeepTheRecentOrder() {
        let files = [Self.file("x/a.swift"), Self.file("y/a.swift")]
        let rows = RecentFilesFilter.rows(files: files, query: "a.swift", root: Self.root, limit: 10)
        #expect(rows.map(\.relativePath) == ["x/a.swift", "y/a.swift"])
    }

    // MARK: The view model's Recent Files mode

    private func viewModel(recent: [URL], opened: CallRecorder<URL>) -> QuickOpenViewModel {
        let controller = ProjectIndexController(
            root: Self.root, errors: WorkspaceErrorReporter(), logger: WorkspaceFixture.logger
        )
        let viewModel = QuickOpenViewModel(projectRoot: Self.root, index: controller)
        viewModel.recentFiles = { recent }
        viewModel.onOpenRecentFile = { opened.record($0) }
        viewModel.onOpenFile = { _ in Issue.record("Recent Files opens through onOpenRecentFile") }
        return viewModel
    }

    @Test func recentModeListsFiltersAndOpensTheTab() {
        let opened = CallRecorder<URL>()
        let viewModel = viewModel(recent: Self.files, opened: opened)
        viewModel.present(.recentFiles)
        #expect(viewModel.mode == .recentFiles)
        #expect(viewModel.rows.map(\.relativePath) == ["src/b.swift", "README.md", "src/app/main.swift"])
        #expect(!viewModel.isIndexing, "Recent Files never waits for the index")
        viewModel.confirm()
        #expect(opened.values == [Self.file("src/b.swift")], "↩ at once switches back to the previous tab")
        #expect(!viewModel.isPresented)

        viewModel.present(.recentFiles)
        viewModel.query = "readme"
        #expect(viewModel.rows.map(\.relativePath) == ["README.md"])
        viewModel.query = "qqq"
        #expect(viewModel.showsNoMatches)
        #expect(!viewModel.showsNoRecentFiles)
    }

    @Test func recentModeWithoutTabsSaysSo() {
        let viewModel = viewModel(recent: [], opened: CallRecorder<URL>())
        viewModel.present(.recentFiles)
        #expect(viewModel.showsNoRecentFiles)
        #expect(!viewModel.showsNoMatches)
        viewModel.dismiss()
        viewModel.present()
        #expect(viewModel.mode == .files, "Go to File resets the mode")
        #expect(!viewModel.showsNoRecentFiles)
    }
}
