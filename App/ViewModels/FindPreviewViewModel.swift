import CoreKit
import Foundation
import Observation
import os

/// The Find in Files popup's read-only preview of the selected match: up to `Limits.findPreviewMaxContextLines` lines
/// above and below it (the view shows as many whole lines of them as fit), in the theme's syntax colours.
///
/// The file is read through the editor's `TextFileServicing` with the editor's size limits (`Limits.textFiles`): a
/// binary or too-large file shows a notice, and a file above the editable size shows without colours, as in the
/// editor. A file the search never reads (`ProjectPathRules.isSensitive`: dotenv files, SSH keys, keychains) or a
/// path outside the project is never read here either. Nothing is ever written. A newer selection cancels an older
/// read (generation counter); the last file read is kept, so moving over one file's matches reads it once (reread
/// when the match line no longer reads as the search found it).
@MainActor
@Observable
final class FindPreviewViewModel {
    private(set) var state: FindPreviewState = .notice(.noSelection)

    @ObservationIgnored let projectRoot: URL
    @ObservationIgnored private let service: any TextFileServicing
    @ObservationIgnored private let limits: TextFileLimits
    @ObservationIgnored private let contextLines: Int
    @ObservationIgnored private let logger: Logger
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var source: FindPreviewSource?
    /// The running read (awaited by tests).
    @ObservationIgnored private(set) var loadTask: Task<Void, Never>?

    init(
        projectRoot: URL,
        service: any TextFileServicing,
        logger: Logger,
        limits: TextFileLimits = Limits.textFiles,
        contextLines: Int = Limits.findPreviewMaxContextLines
    ) {
        self.projectRoot = projectRoot
        self.service = service
        self.logger = logger
        self.limits = limits
        self.contextLines = contextLines
    }

    /// Shows the lines around `match` (`nil`: no selection). Returns the read's task (awaited by tests).
    @discardableResult
    func show(_ match: ContentSearchMatch?) -> Task<Void, Never> {
        loadTask?.cancel()
        generation += 1
        let current = generation
        guard let match else {
            state = .notice(.noSelection)
            return Task {}
        }
        let url = projectRoot.appending(path: match.relativePath, directoryHint: .notDirectory)
        guard !ProjectPathRules.isSensitive(match.relativePath),
              ProjectPathRules.relativePath(of: url, root: projectRoot) != nil
        else {
            state = .notice(.unavailable)
            return Task {}
        }
        let task = Task { [weak self] in
            guard let self else { return }
            await load(match, url: url, generation: current)
        }
        loadTask = task
        return task
    }

    // MARK: Private

    private func load(_ match: ContentSearchMatch, url: URL, generation current: Int) async {
        let source: FindPreviewSource
        if let cached = self.source, cached.isCurrent(for: match) {
            source = cached
        } else {
            guard let loaded = await read(match, url: url, generation: current) else {
                return
            }
            source = loaded
        }
        let excerpt = await source.excerpt(around: match, context: contextLines)
        guard current == generation, !Task.isCancelled else { return }
        self.source = source
        state = excerpt.map { .excerpt($0) } ?? .notice(.lineGone)
    }

    /// Reads `url`; a notice instead (state set) when it is not text, too large or unreadable; `nil` then, or when a
    /// newer selection replaced this one.
    private func read(_ match: ContentSearchMatch, url: URL, generation current: Int) async -> FindPreviewSource? {
        let result: TextFileLoadResult
        do throws(TextFileError) {
            result = try await service.load(url, limits: limits)
        } catch {
            guard current == generation else { return nil }
            logger.error("Find in Files preview could not read a file")
            state = .notice(.failed(reason: error.localizedDescription))
            return nil
        }
        guard current == generation, !Task.isCancelled else { return nil }
        switch result {
        case let .text(snapshot):
            return await FindPreviewSource.make(relativePath: match.relativePath, snapshot: snapshot)
        case .binary:
            state = .notice(.binary)
        case .tooLarge:
            state = .notice(.tooLarge)
        }
        return nil
    }
}
