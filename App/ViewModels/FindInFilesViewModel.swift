import CoreKit
import Foundation
import Observation
import os

/// Find in Files (⇧⌘F), shown by the Find in Files popup (`FindInFilesPopupViewModel`): the query, its options and
/// the grouped results.
///
/// Every change of the query, an option or a glob field schedules a search after `debounce` (`Timing
/// .findInFilesDebounce`), cancelling the scheduled or running one, and shows "Searching…" at once; Return searches at
/// once. The searcher is the
/// workspace's choice (`git grep` inside a repository, the folder walk otherwise); ignored and hidden files follow the
/// tree's toggles (`scope`). At most `Limits.findInFilesResultLimit` lines are kept ("Showing first N results").
/// An invalid regular expression shows under the field; other failures go to the window's error banner. A click on a
/// line opens its file at the first match (`onOpen`, columns converted from UTF-16 to characters).
@MainActor
@Observable
final class FindInFilesViewModel {
    typealias Sleep = @Sendable (Duration) async throws -> Void

    var query = "" {
        didSet {
            if query != oldValue {
                scheduleSearch()
            }
        }
    }

    var isCaseSensitive = false {
        didSet {
            if isCaseSensitive != oldValue {
                scheduleSearch()
            }
        }
    }

    var isWholeWord = false {
        didSet {
            if isWholeWord != oldValue {
                scheduleSearch()
            }
        }
    }

    var isRegex = false {
        didSet {
            if isRegex != oldValue {
                scheduleSearch()
            }
        }
    }

    /// Comma-separated include globs ("*.swift, docs/*").
    var includeText = "" {
        didSet {
            if includeText != oldValue {
                scheduleSearch()
            }
        }
    }

    /// Comma-separated exclude globs.
    var excludeText = "" {
        didSet {
            if excludeText != oldValue {
                scheduleSearch()
            }
        }
    }

    /// The include / exclude fields are shown.
    var showsFilters = false

    /// The selected result line (the popup's ↑/↓ and clicks, the sidebar's last clicked line): kept while a new search
    /// still lists it, else the first line (`FindResultSelection`).
    var selectedLine: FindLineID?

    private(set) var groups: [FindResultGroup] = []
    private(set) var isTruncated = false
    private(set) var isSearching = false
    /// "The regular expression is not valid." under the field.
    private(set) var patternError: String?
    /// The query of the shown results (`nil` before the first search or after clearing).
    private(set) var searchedQuery: ContentSearchQuery?

    @ObservationIgnored let projectRoot: URL
    /// Matching lines kept per search (`Limits.findInFilesResultLimit`; "Showing first N results" beyond it).
    @ObservationIgnored let resultLimit: Int
    @ObservationIgnored private let errors: WorkspaceErrorReporter
    @ObservationIgnored private let logger: Logger
    @ObservationIgnored private let sleep: Sleep
    @ObservationIgnored private let debounce: Duration
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private(set) var searchTask: Task<Void, Never>?
    /// The searcher for this project right now (set by the workspace).
    @ObservationIgnored var searcher: (@MainActor () -> (any ContentSearching)?)?
    /// The tree's toggles: hidden files and .gitignore (set by the workspace).
    @ObservationIgnored var scope: (@MainActor () -> FileIndexOptions)?
    /// Opens a file at a 1-based line, character column and character length (set by the workspace).
    @ObservationIgnored var onOpen: (@MainActor (URL, Int, Int, Int) -> Void)?

    init(
        projectRoot: URL,
        errors: WorkspaceErrorReporter,
        logger: Logger,
        resultLimit: Int = Limits.findInFilesResultLimit,
        debounce: Duration = Timing.findInFilesDebounce,
        sleep: @escaping Sleep = { try await Task.sleep(for: $0) }
    ) {
        self.projectRoot = projectRoot
        self.resultLimit = resultLimit
        self.errors = errors
        self.logger = logger
        self.debounce = debounce
        self.sleep = sleep
    }

    /// The number of matching lines shown.
    var matchCount: Int {
        groups.reduce(0) { $0 + $1.matches.count }
    }

    /// "No results": the shown search is for the current query and found nothing.
    var showsNoResults: Bool {
        !isSearching && patternError == nil && searchedQuery != nil && searchedQuery == currentQuery && groups.isEmpty
    }

    /// The search the fields describe now.
    var currentQuery: ContentSearchQuery {
        let scope = scope?() ?? FileIndexOptions()
        return ContentSearchQuery(
            pattern: query,
            isCaseSensitive: isCaseSensitive,
            isWholeWord: isWholeWord,
            isRegex: isRegex,
            includeGlobs: GlobList.patterns(in: includeText),
            excludeGlobs: GlobList.patterns(in: excludeText),
            includeIgnored: !scope.respectsGitignore,
            includeHidden: scope.includeHidden
        )
    }

    /// The tree's toggles changed: a shown search runs again with them.
    func scopeChanged() {
        if !query.isEmpty {
            scheduleSearch()
        }
    }

    /// Searches after the debounce, replacing any scheduled or running search. Returns the task (awaited by tests).
    @discardableResult
    func scheduleSearch() -> Task<Void, Never> {
        start(debounced: true)
    }

    /// Return in the query field: searches now. Returns the task (awaited by tests).
    @discardableResult
    func searchNow() -> Task<Void, Never> {
        start(debounced: false)
    }

    /// A click on a result line: opens its file with the line's first match selected.
    func open(_ match: ContentSearchMatch) {
        let utf16Range = match.matchRanges.first ?? (match.column - 1 ..< match.column - 1)
        let location = CharacterColumn.location(of: utf16Range, in: match.lineText)
        let url = projectRoot.appending(path: match.relativePath, directoryHint: .notDirectory)
        onOpen?(url, match.line, location.column, location.length)
    }

    // MARK: Private

    private func start(debounced: Bool) -> Task<Void, Never> {
        searchTask?.cancel()
        generation += 1
        let current = generation
        let query = currentQuery
        guard !query.pattern.isEmpty else {
            clear()
            return Task {}
        }
        isSearching = true // "Searching…" from the change on, through the debounce (UX1-19).
        let task = Task { [weak self, sleep, debounce] in
            if debounced {
                do {
                    try await sleep(debounce)
                } catch {
                    return // Cancelled by a newer change while waiting.
                }
            }
            guard !Task.isCancelled else { return }
            await self?.run(query, generation: current)
        }
        searchTask = task
        return task
    }

    private func run(_ query: ContentSearchQuery, generation current: Int) async {
        guard let makeSearcher = searcher, let searcher = makeSearcher() else {
            isSearching = false // No searcher yet: nothing runs.
            return
        }
        let result: ContentSearchResult
        do throws(SearchError) {
            result = try await searcher.search(query, in: projectRoot, limit: resultLimit)
        } catch {
            guard current == generation else { return }
            failed(error, query: query)
            return
        }
        guard current == generation, !Task.isCancelled else { return }
        isSearching = false
        patternError = nil
        groups = FindResultGroup.groups(from: result, root: projectRoot)
        selectedLine = FindResultSelection.reconciled(selectedLine, in: groups)
        isTruncated = result.isTruncated
        searchedQuery = query
        logger.debug("Find in Files showed \(result.matches.count) lines")
    }

    private func failed(_ error: SearchError, query: ContentSearchQuery) {
        if case .cancelled = error {
            return // A newer search replaced it.
        }
        isSearching = false
        groups = []
        selectedLine = nil
        isTruncated = false
        searchedQuery = query
        if case .invalidPattern = error {
            patternError = error.errorDescription
            return
        }
        patternError = nil
        logger.error("Find in Files failed")
        errors.report(error)
    }

    private func clear() {
        isSearching = false
        groups = []
        selectedLine = nil
        isTruncated = false
        patternError = nil
        searchedQuery = nil
    }
}
