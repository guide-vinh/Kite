import AppKit
import Observation

/// The workspace's real file icons: looked up through `FileIconProviding` off the main actor and kept in an LRU cache
/// of `Limits.fileIconCacheSize` entries. Views read `image(for:)` (nil until loaded: they show a symbol meanwhile)
/// and call `load(_:)` from a `.task`; the main actor only awaits, it never does the lookup.
@MainActor
@Observable
final class FileIconStore {
    /// Bumped when an icon arrives, so views re-read `image(for:)`. Recency updates on cache hits do not bump it
    /// (they would re-render every visible row).
    private(set) var revision = 0

    @ObservationIgnored private var cache: LRUCache<FileIconKey, NSImage>
    @ObservationIgnored private let provider: any FileIconProviding
    @ObservationIgnored private var pending: Set<FileIconKey> = []

    init(provider: any FileIconProviding, capacity: Int = Limits.fileIconCacheSize) {
        self.provider = provider
        cache = LRUCache(capacity: capacity)
    }

    /// Number of cached icons.
    var cachedCount: Int {
        cache.count
    }

    /// Whether `key` is being looked up right now.
    func isLoading(_ key: FileIconKey) -> Bool {
        pending.contains(key)
    }

    /// The cached icon for `key`, or `nil` while it is not loaded (does not change the cache's recency).
    func image(for key: FileIconKey) -> NSImage? {
        _ = revision
        return cache.peek(key)
    }

    /// Loads `key`'s icon unless it is cached or already loading. A cache hit only refreshes its recency.
    func load(_ key: FileIconKey) async {
        if cache.value(for: key) != nil {
            return
        }
        guard !pending.contains(key) else {
            return
        }
        pending.insert(key)
        let image = await provider.icon(for: key)
        pending.remove(key)
        cache.insert(image, for: key)
        revision += 1
    }
}
