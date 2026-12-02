import CoreKit
import Foundation
import os

/// Reads one Claude Code transcript for the Chat view and follows it (CHATVIEW design §4; ADR 2026-12-02): tail
/// first, then the whole file up to `maxBytes`, then every append. Read-only, off the main thread; only counts are
/// logged, never content or paths.
public actor ClaudeChatTranscriptTail: ChatTranscriptReading {
    private let sizes: ChatTranscriptReadSizes
    private let coalesce: Duration
    private let logger: Logger
    /// Bumped by every open and close, so work started for an earlier file is dropped.
    private var generation = 0
    private var url: URL?
    private var continuation: AsyncStream<ChatTranscriptEvent>.Continuation?
    private var state: ChatTranscriptState?
    private var watcher: ChatFileWatcher?
    private var refreshTask: Task<Void, Never>?
    private var isLoading = false

    public init(
        logger: Logger,
        sizes: ChatTranscriptReadSizes = .standard,
        coalesce: Duration = ProcessKitTiming.chatTranscriptCoalesce
    ) {
        self.logger = logger
        self.sizes = sizes
        self.coalesce = coalesce
    }

    public func open(_ file: URL) -> AsyncStream<ChatTranscriptEvent> {
        close()
        let (stream, continuation) = AsyncStream.makeStream(
            of: ChatTranscriptEvent.self, bufferingPolicy: .unbounded
        )
        let current = generation
        continuation.onTermination = { [weak self] _ in
            Task { await self?.close(ifCurrent: current) }
        }
        self.continuation = continuation
        url = file
        Task { await load(current) }
        return stream
    }

    public func close() {
        generation += 1
        continuation?.finish()
        continuation = nil
        url = nil
        stopFollowing()
    }

    public func imageData(_ image: ChatImageRef) throws(ChatTranscriptError) -> Data {
        let line = try referencedLine(image.location)
        guard let data = ChatContentLookup.imageData(in: line, at: image.location.blockPath) else {
            throw .contentUnavailable
        }
        return data
    }

    public func toolResultText(_ result: ChatContentRef) throws(ChatTranscriptError) -> String {
        let line = try referencedLine(result)
        guard let text = ChatContentLookup.toolResultText(in: line, at: result.blockPath) else {
            throw .contentUnavailable
        }
        return text
    }

    public func toolInputText(_ input: ChatContentRef) throws(ChatTranscriptError) -> String {
        let line = try referencedLine(input)
        guard let text = ChatContentLookup.toolInputText(in: line, at: input.blockPath) else {
            throw .contentUnavailable
        }
        return text
    }

    // MARK: - Loading and following

    private func load(_ current: Int) async {
        guard current == generation, let url else {
            return
        }
        isLoading = true
        stopFollowing()
        let loader = ChatTranscriptLoader(sizes: sizes)
        let continuation = continuation
        let started = ContinuousClock.now
        let result = await Task.detached(priority: .userInitiated) {
            loader.load(url) { continuation?.yield(.delta($0)) }
        }.value
        guard current == generation else {
            return
        }
        isLoading = false
        switch result {
        case let .failure(error):
            end(with: .failed(error))
        case let .success(loaded):
            log(loaded, duration: ContinuousClock.now - started)
            state = loaded
            follow(url, current)
            await refresh(current)
        }
    }

    private func follow(_ url: URL, _ current: Int) {
        watcher = ChatFileWatcher(url) { [weak self] change in
            Task { await self?.fileChanged(change, current) }
        }
        if watcher == nil {
            logger.debug("Chat transcript: the file cannot be watched")
        }
    }

    private func fileChanged(_ change: ChatFileWatcher.Change, _ current: Int) {
        guard current == generation else {
            return
        }
        switch change {
        case .removed:
            end(with: .fileRemoved)
        case .modified:
            guard refreshTask == nil else {
                return
            }
            let coalesce = coalesce
            refreshTask = Task { [weak self] in
                // `try?`: a cancelled pause means the file was closed; `refresh` then sees a newer generation.
                try? await Task.sleep(for: coalesce)
                await self?.refresh(current)
            }
        }
    }

    /// Reads what was appended since the last read; reloads when the file was truncated or replaced.
    private func refresh(_ current: Int) async {
        refreshTask = nil
        guard current == generation, !isLoading, var state, let url else {
            return
        }
        do {
            let file = try ChatTranscriptFile(url)
            guard file.inode == state.inode, file.size >= state.offset else {
                logger.debug("Chat transcript: truncated or replaced, reloading")
                await load(current)
                return
            }
            guard file.size > state.offset else {
                return
            }
            let delta = try state.append(file.read(at: state.offset, count: file.size - state.offset))
            self.state = state
            if !delta.isEmpty {
                logger
                    .debug("Chat transcript: +\(delta.inserted.count) ~\(delta.updated.count) -\(delta.removed.count)")
                continuation?.yield(.delta(delta))
            }
        } catch {
            end(with: error.isNotFound ? .fileRemoved : .failed(error))
        }
    }

    private func end(with event: ChatTranscriptEvent) {
        logger.debug("Chat transcript: ended (\(event.logLabel, privacy: .public))")
        continuation?.yield(event)
        continuation?.finish()
        continuation = nil
        stopFollowing()
    }

    private func stopFollowing() {
        watcher?.cancel()
        watcher = nil
        refreshTask?.cancel()
        refreshTask = nil
        state = nil
    }

    private func close(ifCurrent current: Int) {
        if current == generation {
            close()
        }
    }

    private func referencedLine(_ reference: ChatContentRef) throws(ChatTranscriptError) -> Data {
        guard let url else {
            throw .contentUnavailable
        }
        let file = try ChatTranscriptFile(url)
        let line = try file.read(at: reference.lineOffset, count: reference.lineLength)
        guard line.count == reference.lineLength else {
            throw .contentUnavailable
        }
        return line
    }

    private func log(_ state: ChatTranscriptState, duration: Duration) {
        let stats = state.builder.stats
        let milliseconds = duration.components.seconds * 1000 + duration.components.attoseconds / 1_000_000_000_000_000
        logger.debug("""
        Chat transcript: \(state.builder.items.count) items from \(stats.decoded) lines, \(stats.skipped) skipped, \
        \(stats.malformed) malformed, \(stats.unknown) unknown, \(state.offset) B in \(milliseconds) ms
        """)
    }
}
