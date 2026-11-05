import Foundation
import TerminalCore

/// The find state of one terminal view (brief T12 B3, TE-IN-12): the query, the case option, the last result and the
/// current match, and the search that runs **off the main thread**. Each `schedule` starts a new generation: it
/// cancels the previous search (its `shouldContinue` turns false) and drops any result of an older generation.
/// The snapshot of the screen is taken on the main actor when the debounce ends; `TerminalSearch` runs on the global
/// executor (`@concurrent`); the result is applied on the main actor. Queries are never logged.
@MainActor
final class TerminalFindController {
    let bar = TerminalFindBar()
    /// The bar is in the view and the highlights are drawn.
    var isShown = false
    private(set) var query = ""
    private(set) var options = TerminalSearchOptions()
    private(set) var result = TerminalSearchResult.empty
    /// The index of the current match in `result.matches`; nil when there is none.
    private(set) var currentIndex: Int?
    /// The running (or last) search; tests await its value.
    private(set) var searchTask: Task<Void, Never>?
    /// How long `schedule(debounced: true)` waits first.
    var debounce = TerminalKitTiming.findDebounce
    /// Most matches kept (`TerminalLimits.maxFindMatches`).
    var cap = TerminalLimits.maxFindMatches
    private var generation = 0

    /// The current match, if any.
    var currentMatch: TerminalSearchMatch? {
        currentIndex.flatMap { result.matches.indices.contains($0) ? result.matches[$0] : nil }
    }

    func setQuery(_ newQuery: String) {
        query = newQuery
    }

    func setCaseSensitive(_ caseSensitive: Bool) {
        options.caseSensitive = caseSensitive
    }

    /// Starts a search for the current query and options (after `debounce` when `debounced`), cancelling the one
    /// before. `snapshot` is read on the main actor when the search starts (nil: the view is gone); `completion` gets
    /// the result of this generation only (never of a cancelled or replaced one).
    func schedule(
        debounced: Bool,
        snapshot: @escaping @MainActor () -> TerminalScreen?,
        completion: @escaping @MainActor (TerminalSearchResult) -> Void
    ) {
        searchTask?.cancel()
        generation += 1
        let generation = generation
        let query = query
        let options = options
        let cap = cap
        let delay = debounced ? debounce : .zero
        searchTask = Task { [weak self] in
            if delay > .zero {
                do {
                    try await Task.sleep(for: delay)
                } catch {
                    return // Cancelled while waiting: a newer search or `cancel()` replaced this one.
                }
            }
            guard let self, self.generation == generation, !Task.isCancelled, let screen = snapshot() else {
                return
            }
            let found = await Self.search(query: query, options: options, screen: screen, cap: cap)
            guard self.generation == generation, !found.isCancelled else {
                return
            }
            completion(found)
        }
    }

    /// Stops the running search; its result, if it still arrives, is dropped.
    func cancel() {
        generation += 1
        searchTask?.cancel()
    }

    /// Takes `newResult`; the current match becomes the first one at or after `anchor`, else the last one.
    func apply(_ newResult: TerminalSearchResult, anchor: TerminalTextPosition) {
        result = newResult
        guard !newResult.matches.isEmpty else {
            currentIndex = nil
            return
        }
        currentIndex = newResult.matches.firstIndex { $0.start >= anchor } ?? newResult.matches.count - 1
    }

    /// Drops the result and the current match (the bar closed).
    func clearResult() {
        result = .empty
        currentIndex = nil
    }

    /// Moves to the next (or previous) match, wrapping around; false when there are no matches.
    @discardableResult
    func step(forward: Bool) -> Bool {
        let count = result.matches.count
        guard count > 0 else {
            return false
        }
        guard let index = currentIndex else {
            currentIndex = forward ? 0 : count - 1
            return true
        }
        currentIndex = (index + (forward ? 1 : count - 1)) % count
        return true
    }

    /// The search itself, on the global executor; stops early when the calling task is cancelled.
    @concurrent
    private nonisolated static func search(
        query: String, options: TerminalSearchOptions, screen: TerminalScreen, cap: Int
    ) async -> TerminalSearchResult {
        TerminalSearch.search(
            query: query, options: options, in: TerminalBufferReader(screen: screen), cap: cap,
            shouldContinue: { !Task.isCancelled }
        )
    }
}
