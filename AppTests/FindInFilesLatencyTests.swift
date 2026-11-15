import CoreKit
import Foundation
@testable import Kite
import Testing

/// UX1-19: Find in Files answers a keystroke at once. "Searching…" shows from the change on (through the debounce),
/// and the debounce is the short 150 ms of `Timing.findInFilesDebounce`.
@MainActor
struct FindInFilesLatencyTests {
    private static let root = URL(filePath: "/project", directoryHint: .isDirectory)

    private let searcher = FakeContentSearcher()
    private let sleeper = FakeSleeper()

    private func makeViewModel(withSearcher: Bool = true) -> FindInFilesViewModel {
        let sleeper = sleeper
        let viewModel = FindInFilesViewModel(
            projectRoot: Self.root, errors: WorkspaceErrorReporter(), logger: WorkspaceFixture.logger,
            sleep: { try await sleeper.sleep($0) }
        )
        let searcher = searcher
        viewModel.searcher = { withSearcher ? searcher : nil }
        viewModel.scope = { FileIndexOptions() }
        return viewModel
    }

    @Test func theDebounceIs150Milliseconds() async {
        #expect(Timing.findInFilesDebounce == .milliseconds(150))
        let viewModel = makeViewModel()
        viewModel.query = "foo"
        #expect(await Poll.until { await sleeper.pendingCount == 1 })
        #expect(await sleeper.durations == [.milliseconds(150)])
        await sleeper.advance()
        await viewModel.searchTask?.value
    }

    /// Failed before UX1-19: `isSearching` became `true` only once the debounce had ended.
    @Test func searchingShowsAtOnceWhenTheQueryChanges() async {
        let viewModel = makeViewModel()
        viewModel.query = "foo"
        #expect(viewModel.isSearching, "set in the same turn as the keystroke, before the debounce sleeps")
        #expect(!viewModel.showsNoResults)
        #expect(await Poll.until { await sleeper.pendingCount == 1 })
        #expect(viewModel.isSearching, "still searching while the debounce waits")
        #expect(await searcher.queries.isEmpty, "the search itself still waits for the pause")
        await sleeper.advance()
        await viewModel.searchTask?.value
        #expect(!viewModel.isSearching)
        #expect(viewModel.searchedQuery?.pattern == "foo")
    }

    @Test func anOptionChangeShowsSearchingAtOnceToo() async {
        let viewModel = makeViewModel()
        viewModel.query = "foo"
        #expect(await Poll.until { await sleeper.pendingCount == 1 })
        await sleeper.advance()
        await viewModel.searchTask?.value
        #expect(!viewModel.isSearching)
        viewModel.isCaseSensitive = true
        #expect(viewModel.isSearching)
        #expect(await Poll.until { await sleeper.pendingCount == 1 })
        await sleeper.advance()
        await viewModel.searchTask?.value
        #expect(!viewModel.isSearching)
    }

    @Test func clearingTheQueryEndsSearchingAtOnce() {
        let viewModel = makeViewModel()
        viewModel.query = "foo"
        #expect(viewModel.isSearching)
        viewModel.query = ""
        #expect(!viewModel.isSearching)
    }

    /// No searcher (git not ready yet): the debounce ends with nothing to run, so "Searching…" does not stay.
    @Test func withoutASearcherSearchingEndsAfterTheDebounce() async {
        let viewModel = makeViewModel(withSearcher: false)
        viewModel.query = "foo"
        #expect(viewModel.isSearching)
        #expect(await Poll.until { await sleeper.pendingCount == 1 })
        await sleeper.advance()
        await viewModel.searchTask?.value
        #expect(!viewModel.isSearching)
    }
}
