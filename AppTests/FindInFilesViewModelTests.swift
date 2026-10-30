import CoreKit
import Foundation
@testable import Kite
import Testing

/// Find in Files' view model over a scripted searcher and a manual debounce clock.
@MainActor
struct FindInFilesViewModelTests {
    private static let root = URL(filePath: "/project", directoryHint: .isDirectory)

    @MainActor
    private struct Harness {
        let searcher = FakeContentSearcher()
        let sleeper = FakeSleeper()
        let errors = WorkspaceErrorReporter()
        let viewModel: FindInFilesViewModel
        let opened = CallRecorder<[String]>()

        init(scope: FileIndexOptions = FileIndexOptions()) {
            let sleeper = sleeper
            viewModel = FindInFilesViewModel(
                projectRoot: FindInFilesViewModelTests.root, errors: errors, logger: WorkspaceFixture.logger,
                debounce: .milliseconds(300), sleep: { try await sleeper.sleep($0) }
            )
            let searcher = searcher
            viewModel.searcher = { searcher }
            viewModel.scope = { scope }
            let opened = opened
            viewModel.onOpen = { url, line, column, length in
                opened.record([url.path(percentEncoded: false), "\(line)", "\(column)", "\(length)"])
            }
        }
    }

    private static func match(_ path: String, _ line: Int, _ text: String = "foo", ranges: [Range<Int>] = [0 ..< 3])
        -> ContentSearchMatch
    {
        ContentSearchMatch(
            relativePath: path, line: line, column: (ranges.first?.lowerBound ?? 0) + 1, lineText: text,
            matchRanges: ranges
        )
    }

    /// Waits until `count` sleeps are pending, then ends them.
    private func advance(_ harness: Harness, pending count: Int = 1) async {
        #expect(await Poll.until { await harness.sleeper.pendingCount == count })
        await harness.sleeper.advance()
    }

    @Test func typingIsDebouncedIntoOneSearch() async {
        let harness = Harness()
        harness.viewModel.query = "f"
        harness.viewModel.query = "fo"
        harness.viewModel.query = "foo"
        let last = harness.viewModel.searchTask
        await advance(harness)
        await last?.value
        #expect(await harness.searcher.queries.map(\.pattern) == ["foo"])
        #expect(await harness.sleeper.durations.allSatisfy { $0 == .milliseconds(300) })
        #expect(await harness.searcher.limits == [Limits.findInFilesResultLimit])
        #expect(await harness.searcher.roots == [Self.root])
    }

    @Test func aNewChangeCancelsTheRunningSearch() async {
        let harness = Harness()
        await harness.searcher.hold()
        harness.viewModel.query = "foo"
        let first = harness.viewModel.searchTask
        await advance(harness)
        #expect(await Poll.until { await harness.searcher.queries.count == 1 })
        harness.viewModel.isCaseSensitive = true
        await first?.value
        #expect(await harness.searcher.cancelledCount == 1)
        await harness.searcher.release()
        let second = harness.viewModel.searchTask
        await advance(harness)
        await second?.value
        #expect(await harness.searcher.queries.map(\.isCaseSensitive) == [false, true])
    }

    @Test func optionsAndScopeAreMappedToTheQuery() async {
        let harness = Harness(scope: FileIndexOptions(includeHidden: true, respectsGitignore: false))
        harness.viewModel.isWholeWord = true
        harness.viewModel.isRegex = true
        harness.viewModel.includeText = "*.swift, docs/*"
        harness.viewModel.excludeText = "*.min.js"
        harness.viewModel.query = "a|b"
        await harness.viewModel.searchNow().value
        let query = await harness.searcher.queries.last
        #expect(query == ContentSearchQuery(
            pattern: "a|b", isCaseSensitive: false, isWholeWord: true, isRegex: true,
            includeGlobs: ["*.swift", "docs/*"], excludeGlobs: ["*.min.js"], includeIgnored: true, includeHidden: true
        ))
    }

    @Test func resultsAreGroupedWithTheCapNoticeAndTruncation() async {
        let harness = Harness()
        await harness.searcher.setOutcome(.success(ContentSearchResult(
            matches: [Self.match("a.swift", 1), Self.match("a.swift", 7), Self.match("b/c.md", 2)],
            isTruncated: true,
            cappedFiles: ["a.swift"]
        )))
        harness.viewModel.query = "foo"
        await harness.viewModel.searchNow().value
        #expect(harness.viewModel.groups.map(\.relativePath) == ["a.swift", "b/c.md"])
        #expect(harness.viewModel.groups.map(\.isCapped) == [true, false])
        #expect(harness.viewModel.matchCount == 3)
        #expect(harness.viewModel.isTruncated)
        #expect(!harness.viewModel.showsNoResults)
    }

    @Test func noResultsAndClearing() async {
        let harness = Harness()
        harness.viewModel.query = "zzz"
        await harness.viewModel.searchNow().value
        #expect(harness.viewModel.showsNoResults)
        harness.viewModel.query = ""
        #expect(harness.viewModel.groups.isEmpty)
        #expect(!harness.viewModel.showsNoResults)
        #expect(harness.viewModel.searchedQuery == nil)
    }

    @Test func invalidPatternShowsInlineAndOtherErrorsGoToTheBanner() async {
        let harness = Harness()
        await harness.searcher.setOutcome(.failure(.invalidPattern))
        harness.viewModel.isRegex = true
        harness.viewModel.query = "("
        await harness.viewModel.searchNow().value
        #expect(harness.viewModel.patternError == SearchError.invalidPattern.errorDescription)
        #expect(harness.errors.message == nil)

        await harness.searcher.setOutcome(.failure(.git(.commandFailed(exitCode: 2))))
        harness.viewModel.query = "(x)"
        await harness.viewModel.searchNow().value
        #expect(harness.viewModel.patternError == nil)
        #expect(harness.errors.message == SearchError.git(.commandFailed(exitCode: 2)).errorDescription)
    }

    /// A click opens the file with the first match selected, converted to characters ("👍🏽 " is 5 UTF-16 units but
    /// 2 characters).
    @Test func clickOpensAtTheFirstMatchInCharacters() {
        let harness = Harness()
        harness.viewModel.open(Self.match("src/a.swift", 12, "👍🏽 foo foo", ranges: [5 ..< 8, 9 ..< 12]))
        #expect(harness.opened.values == [["/project/src/a.swift", "12", "3", "3"]])
    }

    @Test func clickWithoutRangesPlacesTheCaretAtTheColumn() {
        let harness = Harness()
        harness.viewModel.open(ContentSearchMatch(
            relativePath: "a", line: 3, column: 1, lineText: "x", matchRanges: []
        ))
        #expect(harness.opened.values == [["/project/a", "3", "1", "0"]])
    }

    @Test func returnSearchesWithoutWaitingForTheDebounce() async {
        let harness = Harness()
        harness.viewModel.query = "foo"
        await harness.viewModel.searchNow().value
        #expect(await harness.searcher.queries.count == 1)
        // The debounced search was cancelled: its sleep ends without searching again.
        #expect(await Poll.until { await harness.sleeper.pendingCount == 0 })
        #expect(await harness.searcher.queries.count == 1)
    }
}
