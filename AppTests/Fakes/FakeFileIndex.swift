import CoreKit
import Foundation

/// A `FileIndexing` that records every call and answers searches from a script. A search can be held until
/// `release(_:)` (to test that a stale search's results are dropped).
actor FakeFileIndex: FileIndexing {
    private(set) var rebuilds: [FileIndexOptions] = []
    private(set) var rebuildRoots: [URL] = []
    private(set) var events: [FileChangeEvent] = []
    private(set) var queries: [String] = []
    private var results: [String: [FuzzyMatch]] = [:]
    private var heldQueries: Set<String> = []
    private var waiting: [String: [CheckedContinuation<Void, Never>]] = [:]
    private var rebuildError: SearchError?

    init() {}

    var count: Int {
        0
    }

    func rebuild(root: URL, options: FileIndexOptions) async throws(SearchError) {
        rebuildRoots.append(root)
        rebuilds.append(options)
        if let rebuildError {
            throw rebuildError
        }
    }

    func apply(_ event: FileChangeEvent) async throws(SearchError) {
        events.append(event)
    }

    func search(_ query: String, limit: Int) async -> [FuzzyMatch] {
        queries.append(query)
        if heldQueries.contains(query) {
            await withCheckedContinuation { continuation in
                waiting[query, default: []].append(continuation)
            }
        }
        return Array((results[query] ?? []).prefix(limit))
    }

    func setResults(_ matches: [FuzzyMatch], for query: String) {
        results[query] = matches
    }

    func hold(_ query: String) {
        heldQueries.insert(query)
    }

    /// Lets the held searches for `query` finish.
    func release(_ query: String) {
        heldQueries.remove(query)
        for continuation in waiting.removeValue(forKey: query) ?? [] {
            continuation.resume()
        }
    }

    /// Later rebuilds throw `error`; `nil` lets them succeed again.
    func failRebuilds(with error: SearchError?) {
        rebuildError = error
    }
}
