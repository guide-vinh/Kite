import CoreKit
import Foundation
import Observation
import os

/// The terminal's image viewer (G11, FR-TERM-100…102): a pane beside the terminal showing an image a tab printed, with
/// the image preview's fit, zoom and pixel size (`ImagePreviewViewModel`). It opens only on the user's click or key
/// (`show`, `showMessage`); ←/→ step through the images the tab printed, in print order; Esc closes it and the
/// terminal gets the keyboard back (`onClose`). While open, the shown file is checked every `reloadInterval` and
/// decoded again when it changed on disk. Decoding runs off the main actor within `Limits.previewImages`; a missing,
/// unreadable, too large or non-image file shows a message, never a blank pane.
@MainActor
@Observable
final class TerminalImageViewerViewModel {
    private(set) var isOpen = false
    /// The images the tab printed, oldest first; the shown one is `files[index]`.
    private(set) var files: [URL] = []
    private(set) var index = 0
    private(set) var image: ImagePreviewViewModel?
    private(set) var message: TerminalImageViewerMessage?
    /// The name of an image shown from memory (`showImage`), which has no file.
    private(set) var memoryImageName: String?
    /// Grows each time the viewer is opened by the user: the view takes the keyboard for it.
    private(set) var focusRequest = 0

    /// Gives the keyboard back to the terminal (set by the workspace).
    @ObservationIgnored var onClose: (@MainActor () -> Void)?
    @ObservationIgnored private let images: any ImageFileLoading
    @ObservationIgnored private let fingerprint: @Sendable (URL) async -> FileFingerprint?
    @ObservationIgnored private let quickLook: any QuickLookPresenting
    @ObservationIgnored private let reloadInterval: Duration
    @ObservationIgnored private let logger: Logger
    /// The file and its fingerprint as of the last load.
    @ObservationIgnored private var loaded: (url: URL, fingerprint: FileFingerprint?)?
    /// The load under way or last finished, and the change watch (tests wait on the first).
    @ObservationIgnored private(set) var loadTask: Task<Void, Never>?
    @ObservationIgnored private var watchTask: Task<Void, Never>?

    init(
        images: any ImageFileLoading,
        fingerprint: @escaping @Sendable (URL) async -> FileFingerprint?,
        quickLook: any QuickLookPresenting,
        reloadInterval: Duration = Timing.terminalImageReloadInterval,
        logger: Logger
    ) {
        self.images = images
        self.fingerprint = fingerprint
        self.quickLook = quickLook
        self.reloadInterval = reloadInterval
        self.logger = logger
    }

    /// The shown file; `nil` with no image path (Open Last Image found none).
    var currentURL: URL? {
        files.indices.contains(index) ? files[index] : nil
    }

    var canShowPrevious: Bool {
        index > 0
    }

    var canShowNext: Bool {
        index + 1 < files.count
    }

    /// Opens the viewer on `files[index]` and loads it.
    func show(_ files: [URL], at index: Int) {
        guard files.indices.contains(index) else {
            return
        }
        memoryImageName = nil
        self.files = files
        self.index = index
        open()
        load()
    }

    /// Opens the viewer on an image decoded in memory (CHATVIEW: an image inside a session transcript): no file, so
    /// no stepping, no Quick Look and no reload; nothing is written to disk. `name` is the header's title.
    func showImage(_ decoded: DecodedImage, name: String) {
        files = []
        index = 0
        message = nil
        loaded = nil
        loadTask?.cancel()
        memoryImageName = name
        // The preview model keys its view by URL; this one names the image and is never read.
        image = ImagePreviewViewModel(url: URL(filePath: name, directoryHint: .notDirectory), image: decoded)
        open()
    }

    /// Opens the viewer on a message only (no file).
    func showMessage(_ message: TerminalImageViewerMessage) {
        memoryImageName = nil
        files = []
        index = 0
        image = nil
        self.message = message
        loaded = nil
        loadTask?.cancel()
        open()
    }

    /// The tab's other printed images arrived after the viewer opened on `url`: stepping now goes through `files`,
    /// and the shown image stays as it is. Nothing changes when the viewer moved on or `url` is not among them.
    func takeFiles(_ files: [URL], around url: URL) {
        guard isOpen, currentURL == url, let position = files.firstIndex(of: url) else {
            return
        }
        self.files = files
        index = position
    }

    func showPrevious() {
        guard canShowPrevious else {
            return
        }
        index -= 1
        load()
    }

    func showNext() {
        guard canShowNext else {
            return
        }
        index += 1
        load()
    }

    /// The shown file in the system Quick Look panel, with the other printed images to step through.
    func quickLookCurrent() {
        guard currentURL != nil else {
            return
        }
        quickLook.preview(files, at: index)
    }

    /// Closes the viewer and gives the keyboard back to the terminal.
    func close() {
        guard isOpen else {
            return
        }
        isOpen = false
        loadTask?.cancel()
        watchTask?.cancel()
        watchTask = nil
        image = nil
        message = nil
        memoryImageName = nil
        loaded = nil
        onClose?()
    }

    private func open() {
        isOpen = true
        focusRequest += 1
        startWatching()
    }

    /// Decodes the shown file off the main actor and shows it, or the message for why it cannot.
    private func load() {
        guard let url = currentURL else {
            return
        }
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            await self?.decode(url)
        }
    }

    private func decode(_ url: URL) async {
        let stamp = await fingerprint(url)
        let result = await images.load(url, limits: Limits.previewImages)
        guard !Task.isCancelled, isOpen, currentURL == url else {
            return
        }
        loaded = (url, stamp)
        let name = url.lastPathComponent
        switch result {
        case let .image(decoded):
            image = ImagePreviewViewModel(url: url, image: decoded)
            message = nil
            return
        case _ where stamp == nil:
            message = .missing(name: name) // Nothing at the path: whatever the decoder said, the file is not there.
        case .tooLarge:
            message = .tooLarge(name: name)
        case .undecodable:
            message = .notAnImage(name: name)
        case .unreadable:
            message = .unreadable(name: name)
        }
        image = nil
        logger.debug("The terminal image viewer shows a message instead of an image")
    }

    /// Loads the shown file again when its fingerprint changed since the last load (an agent re-rendered it, or a
    /// missing file appeared). Returns whether it reloaded.
    @discardableResult
    func reloadIfChanged() async -> Bool {
        guard isOpen, let loaded, loaded.url == currentURL else {
            return false
        }
        let now = await fingerprint(loaded.url)
        guard isOpen, now != loaded.fingerprint, self.loaded?.url == loaded.url else {
            return false
        }
        load()
        await loadTask?.value
        return true
    }

    private func startWatching() {
        guard watchTask == nil else {
            return
        }
        let interval = reloadInterval
        watchTask = Task { [weak self] in
            while !Task.isCancelled {
                // `try?`: a cancelled sleep ends the loop at the check above.
                try? await Task.sleep(for: interval)
                guard let self, !Task.isCancelled else {
                    return
                }
                await reloadIfChanged()
            }
        }
    }
}
