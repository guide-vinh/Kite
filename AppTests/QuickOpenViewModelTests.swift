import AppKit
import CoreKit
import Foundation
@testable import Kite
import Testing

/// Quick Open's view model over a scripted index: rows with highlights, selection, confirm, dismiss, stale searches
/// and the empty query.
@MainActor
struct QuickOpenViewModelTests {
    private static let root = URL(filePath: "/project", directoryHint: .isDirectory)

    @MainActor
    private struct Harness {
        let index = FakeFileIndex()
        let controller: ProjectIndexController
        let viewModel: QuickOpenViewModel
        let opened = CallRecorder<URL>()
        let revealed = CallRecorder<URL>()

        init(ready: Bool = true) async {
            controller = ProjectIndexController(
                root: QuickOpenViewModelTests.root, errors: WorkspaceErrorReporter(), logger: WorkspaceFixture.logger
            )
            controller.install(index)
            if ready {
                await controller.rebuild(options: FileIndexOptions()).value
            }
            viewModel = QuickOpenViewModel(projectRoot: QuickOpenViewModelTests.root, index: controller)
            let opened = opened
            let revealed = revealed
            viewModel.onOpenFile = { opened.record($0) }
            viewModel.onRevealFolder = { revealed.record($0) }
        }
    }

    private static func match(_ path: String, directory: Bool = false, offsets: [Int]) -> FuzzyMatch {
        FuzzyMatch(entry: IndexedEntry(relativePath: path, isDirectory: directory), score: 1, matchedOffsets: offsets)
    }

    private func type(_ query: String, into viewModel: QuickOpenViewModel) async {
        viewModel.query = query
        await viewModel.searchTask?.value
    }

    @Test func queryShowsRowsWithHighlightsAndSelectsTheFirst() async {
        let harness = await Harness()
        await harness.index.setResults([
            Self.match("src/main.swift", offsets: [4, 5]),
            Self.match("src", directory: true, offsets: [0, 1]),
        ], for: "ma")
        harness.viewModel.present()
        await type("ma", into: harness.viewModel)
        #expect(harness.viewModel.rows.map(\.relativePath) == ["src/main.swift", "src"])
        #expect(harness.viewModel.rows[0].nameHighlights == [0 ..< 2])
        #expect(harness.viewModel.rows[1].isDirectory)
        #expect(harness.viewModel.selectedIndex == 0)
        #expect(await harness.index.queries == ["ma"])
        #expect(!harness.viewModel.showsNoMatches)
    }

    @Test func arrowsClampAtTheEndsAndANewQueryResetsTheSelection() async {
        let harness = await Harness()
        await harness.index.setResults([Self.match("a", offsets: [0]), Self.match("b/a", offsets: [2])], for: "a")
        await harness.index.setResults([Self.match("ab", offsets: [0, 1])], for: "ab")
        harness.viewModel.present()
        await type("a", into: harness.viewModel)
        harness.viewModel.moveSelection(by: -1)
        #expect(harness.viewModel.selectedIndex == 0)
        harness.viewModel.moveSelection(by: 1)
        harness.viewModel.moveSelection(by: 1)
        #expect(harness.viewModel.selectedIndex == 1)
        await type("ab", into: harness.viewModel)
        #expect(harness.viewModel.selectedIndex == 0)
    }

    @Test func returnOnAFileOpensItAndDismisses() async {
        let harness = await Harness()
        await harness.index.setResults([Self.match("x.swift", offsets: [0]), Self.match("y/x", offsets: [2])], for: "x")
        harness.viewModel.present()
        await type("x", into: harness.viewModel)
        harness.viewModel.moveSelection(by: 1)
        harness.viewModel.confirm()
        #expect(harness.opened.values == [Self.root.appending(path: "y/x", directoryHint: .notDirectory)])
        #expect(harness.revealed.values.isEmpty)
        #expect(!harness.viewModel.isPresented)
    }

    @Test func returnOnAFolderRevealsIt() async {
        let harness = await Harness()
        await harness.index.setResults([Self.match("Sources/Kit", directory: true, offsets: [8])], for: "k")
        harness.viewModel.present()
        await type("k", into: harness.viewModel)
        harness.viewModel.confirm()
        #expect(harness.revealed.values == [Self.root.appending(path: "Sources/Kit", directoryHint: .isDirectory)])
        #expect(harness.opened.values.isEmpty)
    }

    @Test func escapeDismissesWithoutOpening() async {
        let harness = await Harness()
        harness.viewModel.present()
        #expect(harness.viewModel.isPresented)
        harness.viewModel.dismiss()
        #expect(!harness.viewModel.isPresented)
        #expect(harness.opened.values.isEmpty)
    }

    /// The field's AppKit commands drive the view model (↑/↓, Return, Esc).
    @Test func fieldCommandsMoveConfirmAndDismiss() async {
        let harness = await Harness()
        await harness.index.setResults([Self.match("a", offsets: [0]), Self.match("b/a", offsets: [2])], for: "a")
        harness.viewModel.present()
        await type("a", into: harness.viewModel)
        let coordinator = QuickOpenField.Coordinator(viewModel: harness.viewModel)
        let field = NSTextField()
        let textView = NSTextView()
        #expect(coordinator.control(field, textView: textView, doCommandBy: #selector(NSResponder.moveDown(_:))))
        #expect(harness.viewModel.selectedIndex == 1)
        #expect(coordinator.control(field, textView: textView, doCommandBy: #selector(NSResponder.moveUp(_:))))
        #expect(harness.viewModel.selectedIndex == 0)
        #expect(!coordinator.control(field, textView: textView, doCommandBy: #selector(NSResponder.moveLeft(_:))))
        #expect(coordinator.control(field, textView: textView, doCommandBy: #selector(NSResponder.insertNewline(_:))))
        #expect(harness.opened.values == [Self.root.appending(path: "a", directoryHint: .notDirectory)])
        harness.viewModel.present()
        #expect(coordinator.control(
            field, textView: textView, doCommandBy: #selector(NSResponder.cancelOperation(_:))
        ))
        #expect(!harness.viewModel.isPresented)
    }

    /// Typing "a" then "ab" while the "a" search is slow: the stale "a" results never replace "ab"'s.
    @Test func staleSearchResultsAreDropped() async {
        let harness = await Harness()
        await harness.index.setResults([Self.match("a-old", offsets: [0])], for: "a")
        await harness.index.setResults([Self.match("ab-new", offsets: [0, 1])], for: "ab")
        await harness.index.hold("a")
        harness.viewModel.present()
        harness.viewModel.query = "a"
        let stale = harness.viewModel.searchTask
        #expect(await Poll.until { await harness.index.queries == ["a"] })
        await type("ab", into: harness.viewModel)
        #expect(harness.viewModel.rows.map(\.relativePath) == ["ab-new"])
        await harness.index.release("a")
        await stale?.value
        #expect(harness.viewModel.rows.map(\.relativePath) == ["ab-new"])
    }

    @Test func emptyQueryShowsTheOpenTabsOrNothing() async {
        let harness = await Harness()
        harness.viewModel.present()
        #expect(harness.viewModel.rows.isEmpty)
        #expect(!harness.viewModel.showsNoMatches)
        let tab = Self.root.appending(path: "src/a.swift", directoryHint: .notDirectory)
        harness.viewModel.openTabFiles = { [tab] }
        harness.viewModel.present()
        #expect(harness.viewModel.rows.map(\.relativePath) == ["src/a.swift"])
        #expect(await harness.index.queries.isEmpty) // The index is not asked for an empty query.
    }

    @Test func indexingThenNoMatchesThenResultsAfterTheIndexChanges() async {
        let harness = await Harness(ready: false)
        harness.viewModel.present()
        await type("zz", into: harness.viewModel)
        #expect(harness.viewModel.isIndexing)
        #expect(!harness.viewModel.showsNoMatches)
        await harness.controller.rebuild(options: FileIndexOptions()).value
        #expect(!harness.viewModel.isIndexing)
        #expect(harness.viewModel.showsNoMatches)
        await harness.index.setResults([Self.match("zz.txt", offsets: [0, 1])], for: "zz")
        harness.viewModel.indexChanged()
        await harness.viewModel.searchTask?.value
        #expect(harness.viewModel.rows.map(\.relativePath) == ["zz.txt"])
    }
}
