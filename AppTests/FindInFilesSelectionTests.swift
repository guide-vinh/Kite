import CoreKit
import Foundation
@testable import Kite
import Testing

/// The Find in Files view model's selection (the popup's ↑/↓ and Return) over a scripted searcher.
@MainActor
struct FindInFilesSelectionTests {
    private static let root = URL(filePath: "/project", directoryHint: .isDirectory)

    private static func match(_ path: String, _ line: Int) -> ContentSearchMatch {
        ContentSearchMatch(relativePath: path, line: line, column: 1, lineText: "foo", matchRanges: [0 ..< 3])
    }

    private static func result(_ matches: [ContentSearchMatch]) -> Result<ContentSearchResult, SearchError> {
        .success(ContentSearchResult(matches: matches, isTruncated: false))
    }

    private let searcher = FakeContentSearcher()
    private let opened = CallRecorder<String>()

    private func makeViewModel() -> FindInFilesViewModel {
        let viewModel = FindInFilesViewModel(
            projectRoot: Self.root, errors: WorkspaceErrorReporter(), logger: WorkspaceFixture.logger
        )
        let searcher = searcher
        viewModel.searcher = { searcher }
        let opened = opened
        viewModel.onOpen = { url, line, _, _ in
            opened.record("\(url.lastPathComponent):\(line)")
        }
        return viewModel
    }

    private func search(_ viewModel: FindInFilesViewModel, _ matches: [ContentSearchMatch]) async {
        await searcher.setOutcome(Self.result(matches))
        viewModel.query = "foo"
        await viewModel.searchNow().value
    }

    @Test func aSearchSelectsItsFirstLineAndArrowsSkipFileHeaders() async {
        let viewModel = makeViewModel()
        await search(viewModel, [Self.match("a.swift", 2), Self.match("b.swift", 5), Self.match("b.swift", 8)])
        #expect(viewModel.selectedLine == FindLineID(path: "a.swift", line: 2))
        viewModel.moveSelection(by: 1)
        #expect(viewModel.selectedMatch == Self.match("b.swift", 5))
        viewModel.moveSelection(by: 5)
        #expect(viewModel.selectedLine == FindLineID(path: "b.swift", line: 8))
        viewModel.moveSelection(by: -2)
        #expect(viewModel.selectedLine == FindLineID(path: "a.swift", line: 2))
    }

    @Test func aNewSearchKeepsAStillListedSelection() async {
        let viewModel = makeViewModel()
        await search(viewModel, [Self.match("a.swift", 2), Self.match("b.swift", 5)])
        viewModel.select(FindLineID(path: "b.swift", line: 5))
        await searcher.setOutcome(Self.result([Self.match("b.swift", 5), Self.match("c.swift", 1)]))
        await viewModel.searchNow().value
        #expect(viewModel.selectedLine == FindLineID(path: "b.swift", line: 5))
        await searcher.setOutcome(Self.result([Self.match("c.swift", 1)]))
        await viewModel.searchNow().value
        #expect(viewModel.selectedLine == FindLineID(path: "c.swift", line: 1))
    }

    @Test func clearingTheQueryOrAFailedSearchDropsTheSelection() async {
        let viewModel = makeViewModel()
        await search(viewModel, [Self.match("a.swift", 2)])
        viewModel.query = ""
        #expect(viewModel.selectedLine == nil)
        await search(viewModel, [Self.match("a.swift", 2)])
        await searcher.setOutcome(.failure(.invalidPattern))
        await viewModel.searchNow().value
        #expect(viewModel.selectedLine == nil)
        #expect(viewModel.selectedMatch == nil)
    }

    @Test func returnOpensTheSelectedLineOrSearchesWithoutOne() async {
        let viewModel = makeViewModel()
        await search(viewModel, [Self.match("a.swift", 2), Self.match("b.swift", 5)])
        viewModel.moveSelection(by: 1)
        #expect(viewModel.confirmSelection())
        #expect(opened.values == ["b.swift:5"])
        await searcher.setOutcome(Self.result([]))
        await viewModel.searchNow().value
        let searches = await searcher.queries.count
        #expect(!viewModel.confirmSelection())
        await viewModel.searchTask?.value
        #expect(await searcher.queries.count == searches + 1)
        #expect(opened.values == ["b.swift:5"])
    }
}
