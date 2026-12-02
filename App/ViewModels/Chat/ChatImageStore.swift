import CoreKit
import Foundation
import Observation

/// The Chat view's image thumbnails (CHATVIEW, design §4): decoded off the main actor on first sight, kept in an LRU
/// bounded by `Limits.chatImageCacheBytes` (decoded pixel bytes); an evicted thumbnail is decoded again when its row
/// shows again. Transcript images are read by reference (`ChatTranscriptReading.imageData`) and decoded with ImageIO to
/// `Limits.chatThumbnailMaxPixelSize`; files the agent wrote go through the image preview's decoder. Nothing is
/// written to disk.
@MainActor
@Observable
final class ChatImageStore {
    private(set) var states: [ChatImageKey: ChatThumbnailState] = [:]

    @ObservationIgnored private var cache: ChatImageLRU<ChatImageKey, DecodedImage>
    @ObservationIgnored private var tasks: [ChatImageKey: Task<Void, Never>] = [:]
    @ObservationIgnored private let decoder: any ImageDataDecoding
    @ObservationIgnored private let files: any ImageFileLoading
    @ObservationIgnored private let maxPixelSize: Int
    /// Reads a transcript image's bytes (the view model's open reader).
    @ObservationIgnored var readImage: (@Sendable (ChatImageRef) async throws(ChatTranscriptError) -> Data)?

    init(
        decoder: any ImageDataDecoding,
        files: any ImageFileLoading,
        capacity: Int = Limits.chatImageCacheBytes,
        maxPixelSize: Int = Limits.chatThumbnailMaxPixelSize
    ) {
        self.decoder = decoder
        self.files = files
        self.maxPixelSize = maxPixelSize
        cache = ChatImageLRU(capacity: capacity)
    }

    /// The bytes the cache holds now (tests).
    var cachedBytes: Int {
        cache.totalCost
    }

    func state(of key: ChatImageKey) -> ChatThumbnailState? {
        states[key]
    }

    /// Decodes `key` unless it is shown or decoding; returns the task (awaited by tests).
    @discardableResult
    func load(_ key: ChatImageKey) -> Task<Void, Never>? {
        if case .loaded = states[key], cache.value(for: key) != nil {
            return nil
        }
        if let running = tasks[key] {
            return running
        }
        states[key] = .loading
        let task = Task { [weak self] in
            guard let self else {
                return
            }
            let result = await decode(key)
            finish(key, result)
        }
        tasks[key] = task
        return task
    }

    /// Forgets every thumbnail (the view closed, or another transcript opened).
    func removeAll() {
        tasks.values.forEach { $0.cancel() }
        tasks.removeAll()
        cache.removeAll()
        states.removeAll()
    }

    private func decode(_ key: ChatImageKey) async -> ImageFileLoadResult {
        switch key {
        case let .transcript(ref):
            guard let readImage else {
                return .unreadable
            }
            do {
                let data = try await readImage(ref)
                return await decoder.decode(data, maxPixelSize: maxPixelSize, limits: Limits.chatFileImages)
            } catch {
                return .unreadable
            }
        case let .file(url):
            return await files.load(url, limits: Limits.chatFileImages)
        }
    }

    private func finish(_ key: ChatImageKey, _ result: ImageFileLoadResult) {
        tasks[key] = nil
        guard !Task.isCancelled, states[key] == .loading else {
            return
        }
        guard case let .image(decoded) = result else {
            states[key] = .unavailable
            return
        }
        let cost = decoded.image.bytesPerRow * decoded.image.height
        for dropped in cache.insert(decoded, cost: cost, for: key) {
            states[dropped] = nil
        }
        if cache.contains(key) {
            states[key] = .loaded(decoded)
        }
    }
}
