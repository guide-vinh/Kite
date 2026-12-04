import CoreKit
import Foundation
import Observation
import os

/// The Chat view of one terminal tab (CHATVIEW, design §5): a read-only list of the Claude Code session running in
/// it. `open(for:)` asks the tab for its agent process, finds the session's transcript with the shared locator and
/// reads it through a `ChatTranscriptReading` of its own, applying each delta (inserted, updated, removed, reset,
/// title, truncation) to `items`. `refresh(facts:)`, called on the tab's facts poll, finds the transcript again, so
/// `/clear` or `/resume` (a new session id in the same process) switches files, and keeps the "Working · tool" footer.
/// `close()` stops reading: content is read only while the view is open (ADR 2026-12-02 chat view reads one session's
/// content). Nothing is logged but counts and errors.
///
/// The list applies `journal`'s changes in place (`listSequence` grows with each); follow-bottom is the list's report
/// (`noteAtBottom`), and items arriving while the user reads above give the "New messages" pill. The state below is
/// written only by this type and its extensions (`+Deltas`, `+Rows`, `+Links`); views read it and call methods.
@MainActor
@Observable
final class ChatViewModel {
    private(set) var state: ChatViewState = .closed
    var items: [ChatItem] = []
    var title: String?
    var history: ChatHistoryNotice?
    /// The session's working folder: links and tool paths are resolved inside it.
    private(set) var workingFolder: URL?
    var expanded: Set<ChatItem.ID> = []
    /// What expanded tool rows have read on demand.
    var details: [ChatItem.ID: ChatToolDetail] = [:]
    /// Assistant texts whose file mentions are links (only those with at least one link).
    var linkedTexts: [ChatItem.ID: ChatLinkedMarkdown] = [:]
    /// Tool rows whose summary names an existing file under the working folder.
    var toolLinks: [ChatItem.ID: ChatFileLink] = [:]
    var isAtBottom = true
    var hasNewMessages = false
    private(set) var working: ChatWorkingStatus?
    /// The session's status from the latest facts (the composer's Stop and "waiting for a choice", CHATSEND).
    private(set) var sessionStatus: AgentSessionStatus?
    /// Grows with each change for the list (`journal`).
    var listSequence = 0
    /// Grows each time the user asks to jump to the newest row (the pill).
    var scrollToBottomRequest = 0

    let images: ChatImageStore
    @ObservationIgnored var journal = ChatListJournal(capacity: Limits.chatListJournalChanges)
    /// Opens a linked file in Kite's editor at its line (set by whoever shows the view).
    @ObservationIgnored var onOpenFile: (@MainActor (ChatFileLink) -> Void)?
    /// Shows an image of a row in the image viewer, decoded at full size, with a name for its header.
    @ObservationIgnored var onOpenImage: (@MainActor (DecodedImage, String) -> Void)?
    @ObservationIgnored let services: ChatServices
    @ObservationIgnored var indexByID: [ChatItem.ID: Int] = [:]
    @ObservationIgnored var revisions: [ChatItem.ID: Int] = [:]
    @ObservationIgnored var markdownCache: [ChatItem.ID: ChatMarkdownSource] = [:]
    @ObservationIgnored private(set) var reader: (any ChatTranscriptReading)?
    @ObservationIgnored private(set) var transcript: URL?
    @ObservationIgnored private var source: ChatTabSource?
    @ObservationIgnored private var generation = 0
    /// Grows each time reading starts or stops: events of an older stream are dropped.
    @ObservationIgnored private var readGeneration = 0
    @ObservationIgnored var resetsSeen = 0
    /// The stream being read, the latest locate, the latest link pass (tests await them).
    @ObservationIgnored private(set) var streamTask: Task<Void, Never>?
    @ObservationIgnored private(set) var locateTask: Task<Void, Never>?
    @ObservationIgnored var linkTask: Task<Void, Never>?

    init(services: ChatServices) {
        self.services = services
        images = ChatImageStore(decoder: services.imageData, files: services.imageFiles)
    }

    /// Starts showing `source`'s session (closing anything shown before). Returns the locate task.
    @discardableResult
    func open(for source: ChatTabSource) -> Task<Void, Never> {
        close()
        self.source = source
        state = .locating
        return locate()
    }

    /// The facts poll: keeps the footer, and finds the transcript again (a new session in the same process switches
    /// files). Nothing happens while closed.
    @discardableResult
    func refresh(facts: AgentSessionFacts?) -> Task<Void, Never>? {
        working = ChatWorkingStatus(facts)
        sessionStatus = facts?.status
        guard state != .closed, source != nil else {
            return nil
        }
        return locate()
    }

    /// Stops reading and forgets everything read.
    func close() {
        generation += 1
        source = nil
        locateTask?.cancel()
        stopReading()
        replaceItems([])
        title = nil
        history = nil
        working = nil
        sessionStatus = nil
        workingFolder = nil
        state = .closed
    }

    // MARK: Locating

    private func locate() -> Task<Void, Never> {
        let current = generation
        let task = Task { [weak self] in
            guard let self, let source else {
                return
            }
            let process = await source.agentProcess()
            let folder = await source.workingFolder()
            guard current == generation else {
                return
            }
            guard let process, process.kind == .claude else {
                show(.notAgentTab)
                return
            }
            let location = await services.locator.locate(process)
            guard current == generation else {
                return
            }
            apply(location, tabFolder: folder)
        }
        locateTask = task
        return task
    }

    private func apply(_ location: ClaudeSessionLocation, tabFolder: URL?) {
        switch location {
        case let .located(match, transcript):
            workingFolder = URL(filePath: match.workingDirectory, directoryHint: .isDirectory)
            if transcript != self.transcript || state != .showing {
                startReading(transcript)
            }
        case let .transcriptMissing(match):
            workingFolder = URL(filePath: match.workingDirectory, directoryHint: .isDirectory)
            if state == .showing || state == .fileRemoved, !items.isEmpty {
                stopReading(keepingImages: true)
                state = .fileRemoved
            } else {
                show(.transcriptMissing)
            }
        case let .notFound(folders):
            workingFolder = tabFolder
            show(.notFound(foldersSearched: folders))
        }
    }

    /// A state without items: stops reading and clears the list.
    private func show(_ newState: ChatViewState) {
        stopReading()
        replaceItems([])
        history = nil
        state = newState
    }

    // MARK: Reading

    private func startReading(_ file: URL) {
        stopReading()
        replaceItems([])
        history = nil
        let reader = services.makeReader()
        self.reader = reader
        transcript = file
        resetsSeen = 0
        images.readImage = { ref throws(ChatTranscriptError) in
            try await reader.imageData(ref)
        }
        state = .showing
        let current = readGeneration
        streamTask = Task { [weak self] in
            let stream = await reader.open(file)
            for await event in stream {
                guard let self, current == readGeneration else {
                    return
                }
                handle(event)
            }
        }
        services.logger.debug("Chat: reading a session transcript")
    }

    /// Stops the reader; the thumbnails already decoded stay when `keepingImages` (a removed file keeps its rows).
    private func stopReading(keepingImages: Bool = false) {
        readGeneration += 1
        streamTask?.cancel()
        streamTask = nil
        linkTask?.cancel()
        if let reader {
            Task {
                await reader.close()
            }
        }
        reader = nil
        transcript = nil
        images.readImage = nil
        if !keepingImages {
            images.removeAll()
        }
    }

    private func handle(_ event: ChatTranscriptEvent) {
        switch event {
        case let .delta(delta):
            apply(delta)
        case .fileRemoved:
            stopReading(keepingImages: true)
            state = .fileRemoved
            services.logger.info("Chat: the session transcript was removed while shown")
        case let .failed(error):
            show(.failed(error))
            services.logger.error("Chat: the session transcript could not be read")
        }
    }
}
