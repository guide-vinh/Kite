import CoreKit
import Foundation
import os

/// The Quick Open index of one project (`FileIndexing`), kept in memory on its own actor (never the main thread).
///
/// Source of the entries: with `respectsGitignore`, the injected git enumerator (`git ls-files`); when that reports
/// the folder is not a repository (or git is missing), and whenever `respectsGitignore` is off, the folder walk.
/// Logs only counts and durations, never the query or paths.
public actor ProjectFileIndex: FileIndexing {
    let gitEnumerator: (any ProjectFileEnumerating)?
    let walkEnumerator: any ProjectFileEnumerating
    let logger: Logger
    let clock = ContinuousClock()

    var root: URL?
    var options = FileIndexOptions()
    /// The enumerator chosen by the last rebuild; used for incremental updates.
    var activeEnumerator: (any ProjectFileEnumerating)?
    /// `activeEnumerator` is the git enumerator.
    var usesGitSource = false
    var candidates: [FuzzyCandidate] = []
    /// `candidates` in the flat form searched per keystroke; rebuilt after every change of `candidates`.
    var corpus = FuzzyCorpus([]) {
        // Survivor indices refer to the previous corpus: every rebuild or incremental update invalidates them.
        didSet { survivors = nil }
    }

    /// Every candidate that matched the last completed search, for narrowing the next keystroke.
    var survivors: FuzzySurvivors?
    /// Bumped by every rebuild; an enumeration that finishes after a newer rebuild started is discarded.
    var generation = 0

    public init(
        gitEnumerator: (any ProjectFileEnumerating)?,
        walkEnumerator: any ProjectFileEnumerating,
        loggerFactory: LoggerFactory
    ) {
        self.gitEnumerator = gitEnumerator
        self.walkEnumerator = walkEnumerator
        logger = loggerFactory.logger(for: .fileSystemKit)
    }

    public var count: Int {
        candidates.count
    }

    public func rebuild(root: URL, options: FileIndexOptions) async throws(SearchError) {
        generation += 1
        let started = generation
        let start = clock.now
        let (entries, usesGit) = try await enumerateAll(root: root, options: options)
        guard started == generation else { return }
        self.root = root
        self.options = options
        usesGitSource = usesGit
        activeEnumerator = usesGit ? gitEnumerator : walkEnumerator
        candidates = entries.map(FuzzyCandidate.init(entry:))
        corpus = FuzzyCorpus(candidates)
        let elapsed = start.duration(to: clock.now)
        logger.info("Index rebuilt: \(entries.count) entries in \(elapsed, privacy: .public)")
    }

    public func search(_ query: String, limit: Int) async -> [FuzzyMatch] {
        let matcher = FuzzyMatcher(query: query)
        guard !matcher.isEmpty, limit > 0 else { return [] }
        let candidates = candidates
        let corpus = corpus
        var top = TopMatches<Ranked>(capacity: limit) { lhs, rhs in
            Self.ranks(lhs, before: rhs, in: candidates)
        }
        var threshold = FuzzyScoring.impossible
        var matched: [Int] = []
        let completed = corpus.scores(
            query: matcher.query,
            among: survivors?.candidates(for: matcher.query),
            cancellationStride: FileSystemLimits.indexSearchCancellationStride
        ) { index, score in
            matched.append(index)
            // A lower score than the worst kept result can never enter a full list; skip the comparisons.
            guard score >= threshold else { return }
            top.insert(Ranked(score: score, length: corpus.length(of: index), index: index))
            if top.isFull, let worst = top.items.last {
                threshold = worst.score
            }
        }
        guard completed else { return [] }
        survivors = FuzzySurvivors(query: matcher.query, indices: matched)
        return top.items.compactMap { matcher.match(candidates[$0.index]) }
    }

    /// A scored candidate while ranking.
    struct Ranked {
        let score: Int32
        /// UTF-16 length of the matched (NFC) path.
        let length: Int
        let index: Int
    }

    /// Higher score first; then the shorter path; then the path's code units (deterministic).
    private static func ranks(_ lhs: Ranked, before rhs: Ranked, in candidates: [FuzzyCandidate]) -> Bool {
        if lhs.score != rhs.score {
            return lhs.score > rhs.score
        }
        if lhs.length != rhs.length {
            return lhs.length < rhs.length
        }
        let leftPath = candidates[lhs.index].entry.relativePath
        let rightPath = candidates[rhs.index].entry.relativePath
        return leftPath.utf16.lexicographicallyPrecedes(rightPath.utf16)
    }

    /// Every entry under `root`, and whether the git enumerator produced them.
    private func enumerateAll(
        root: URL,
        options: FileIndexOptions
    ) async throws(SearchError) -> ([IndexedEntry], Bool) {
        if options.respectsGitignore, let gitEnumerator {
            do {
                return try await (gitEnumerator.entries(under: root, root: root, options: options), true)
            } catch .git(.notARepository), .git(.gitNotFound) {
                logger.info("Index falls back to the folder walk (no repository or no git)")
            }
        }
        return try await (walkEnumerator.entries(under: root, root: root, options: options), false)
    }
}
