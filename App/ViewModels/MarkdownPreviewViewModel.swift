import EditorKit
import Foundation
import Observation

/// The Markdown preview of one editor tab (FR-EDIT-35, FR-EDIT-36): follows the tab's buffer live and renders it as
/// blocks.
///
/// Every text change (`EditorBuffer.textRevision`) schedules a render after `Timing.markdownPreviewDebounce`; a newer
/// change cancels a waiting one. The render copies the text once on the main actor and parses it off the main actor
/// (a detached task running EditorKit's pure `MarkdownBlockParser`); a generation counter drops a parse that a newer
/// one overtook. Text over `Limits.maxMarkdownPreviewSize` shows a notice instead. Images (`+Images`) and links
/// (`+Links`) load or act only for what the user sees or clicks; nothing is fetched from the network.
@MainActor
@Observable
final class MarkdownPreviewViewModel {
    typealias Sleep = @Sendable (Duration) async throws -> Void
    typealias Parse = @Sendable (String) -> [MarkdownBlock]

    private(set) var content: MarkdownPreviewContent = .waiting
    /// The images seen so far, by their destination as written.
    var images: [String: MarkdownImageState] = [:]
    /// The external link waiting for Open / Cancel.
    var externalLinkPrompt: ExternalLinkPrompt?
    /// The heading anchor to scroll to; the view scrolls and clears it.
    var scrollRequest: String?

    @ObservationIgnored let editor: EditorViewModel
    @ObservationIgnored let project: URL
    @ObservationIgnored let services: EditorPreviewServices
    /// Opens a linked file in this window (set by `EditorTabsViewModel`).
    @ObservationIgnored var onOpenFile: (@MainActor (URL) -> Void)?
    /// The scheduled or running render (awaited by tests).
    @ObservationIgnored private(set) var renderTask: Task<Void, Never>?
    @ObservationIgnored private let debounce: Duration
    @ObservationIgnored private let sleep: Sleep
    @ObservationIgnored private let parse: Parse
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var isStopped = false

    init(
        editor: EditorViewModel,
        project: URL,
        services: EditorPreviewServices,
        debounce: Duration = Timing.markdownPreviewDebounce,
        sleep: @escaping Sleep = { try await Task.sleep(for: $0) },
        parse: @escaping Parse = MarkdownBlockParser.parse
    ) {
        self.editor = editor
        self.project = project
        self.services = services
        self.debounce = debounce
        self.sleep = sleep
        self.parse = parse
        observeText()
        renderTask = schedule(debounced: false)
    }

    /// The preview was turned off or its tab closed: no more renders.
    func stop() {
        isStopped = true
        renderTask?.cancel()
    }

    // MARK: Private

    /// Re-renders on the next change of the open document or its text (a restored tab's first load included).
    private func observeText() {
        withObservationTracking {
            _ = editor.document?.buffer.textRevision
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.textChanged()
            }
        }
    }

    private func textChanged() {
        guard !isStopped else {
            return
        }
        observeText()
        renderTask = schedule(debounced: content != .waiting)
    }

    /// Renders the current text, after the debounce when `debounced`, replacing any scheduled or running render.
    private func schedule(debounced: Bool) -> Task<Void, Never> {
        renderTask?.cancel()
        generation += 1
        let current = generation
        return Task { [weak self, sleep, debounce] in
            if debounced {
                do {
                    try await sleep(debounce)
                } catch {
                    return // Cancelled by a newer change while waiting.
                }
            }
            guard !Task.isCancelled else { return }
            await self?.render(generation: current)
        }
    }

    private func render(generation current: Int) async {
        guard let buffer = editor.document?.buffer else {
            return // Not loaded yet: the load is a change and renders then.
        }
        let text = buffer.text
        guard text.utf8.count <= Limits.maxMarkdownPreviewSize else {
            content = .tooLarge
            return
        }
        let parse = parse
        let rendered = await Task.detached(priority: .userInitiated) {
            MarkdownPreviewContent.blocks(parse(text))
        }.value
        guard current == generation, !isStopped else {
            return
        }
        content = rendered
    }
}
