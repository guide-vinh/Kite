import CoreGraphics
import CoreKit
import Foundation
import Observation

/// The projects' own app icons for the rail, the project switcher and the recents (ADR 2026-11-30
/// project-rail-shows-the-project-icon): looked up through `ProjectIconProviding` off the main actor and kept in an
/// LRU cache of `Limits.projectIconCacheSize` projects, a folder without an icon included (so it is not searched again
/// on every appearance). Avatars read `icon(for:)` (`nil`: they show the initials) and call `load(_:)` from a `.task`.
/// A project's icon is looked up again when the project opens (`refresh(_:)`) and, debounced, when its file events
/// touch an icon place (`handle(_:root:)`); nothing polls. While the setting is off, `icon(for:)` is `nil` and nothing
/// is looked up.
@MainActor
@Observable
final class ProjectIconStore {
    typealias Sleep = @Sendable (Duration) async throws -> Void

    /// Settings > General > Show project icons in the rail (`projectRail.showsProjectIcons`).
    private(set) var isEnabled: Bool
    /// Bumped when an icon arrives or goes, so avatars re-read `icon(for:)`.
    private(set) var revision = 0

    /// An icon with how it sits in its avatar (`ProjectIconFit`), measured once when it arrives.
    private struct Fitted: Equatable {
        let icon: ProjectIcon
        let fit: ProjectIconFit
    }

    @ObservationIgnored private var cache: LRUCache<URL, Fitted?>
    @ObservationIgnored private var lookups: [URL: Task<Void, Never>] = [:]
    @ObservationIgnored private var debounced: [URL: Task<Void, Never>] = [:]
    @ObservationIgnored private let provider: any ProjectIconProviding
    @ObservationIgnored private let limits: ProjectIconLimits
    @ObservationIgnored private let debounce: Duration
    @ObservationIgnored private let sleep: Sleep

    init(
        provider: any ProjectIconProviding,
        isEnabled: Bool,
        limits: ProjectIconLimits = Limits.projectIcons,
        capacity: Int = Limits.projectIconCacheSize,
        debounce: Duration = Timing.projectIconRefreshDebounce,
        sleep: @escaping Sleep = { try await Task.sleep(for: $0) }
    ) {
        self.provider = provider
        self.isEnabled = isEnabled
        self.limits = limits
        self.debounce = debounce
        self.sleep = sleep
        cache = LRUCache(capacity: capacity)
    }

    /// The icon of the project at `url`; `nil` while it is off, not looked up yet, or the folder has none.
    func icon(for url: URL) -> CGImage? {
        _ = revision
        guard isEnabled else {
            return nil
        }
        return cache.peek(url)??.icon.image
    }

    /// How the icon of `url` sits in its avatar: filling it (opaque) or inset on the plate (with transparency).
    func fit(for url: URL) -> ProjectIconFit {
        cache.peek(url)??.fit ?? .inset
    }

    /// Whether the icon of `url` is being looked up right now.
    func isLoading(_ url: URL) -> Bool {
        lookups[url] != nil
    }

    /// Looks the icon of `url` up unless it is known (an icon or none) or already being looked up.
    func load(_ url: URL) async {
        guard isEnabled, cache.value(for: url) == nil else {
            return
        }
        await lookUp(url)
    }

    /// Looks the icon of `url` up again (the project was opened): the known one stays until the new one arrives.
    func refresh(_ url: URL) async {
        guard isEnabled else {
            return
        }
        await lookUp(url)
    }

    /// A file event of the project at `root`: when it may have changed an icon place, the icon is looked up again
    /// once the events have been quiet for `Timing.projectIconRefreshDebounce`. Returns that wait (awaited by tests).
    @discardableResult
    func handle(_ event: FileChangeEvent, root: URL) -> Task<Void, Never>? {
        guard isEnabled, provider.mayChangeIcon(event, root: root) else {
            return nil
        }
        debounced[root]?.cancel()
        let task = Task { [weak self, sleep, debounce] in
            do {
                try await sleep(debounce)
            } catch {
                return // Cancelled: a later event restarted the wait.
            }
            await self?.refresh(root)
        }
        debounced[root] = task
        return task
    }

    /// Settings > General's switch: off drops every icon (the avatars show their initials again); on looks them up
    /// again as the avatars ask.
    func setEnabled(_ enabled: Bool) {
        guard enabled != isEnabled else {
            return
        }
        isEnabled = enabled
        if !enabled {
            lookups.values.forEach { $0.cancel() }
            debounced.values.forEach { $0.cancel() }
            lookups.removeAll()
            debounced.removeAll()
            cache = LRUCache(capacity: cache.capacity)
        }
        revision += 1
    }

    /// One lookup per project at a time: a second caller waits for the running one.
    private func lookUp(_ url: URL) async {
        if let running = lookups[url] {
            await running.value
            return
        }
        let task = Task { [provider, limits] in
            let icon = await provider.icon(for: url, limits: limits)
            guard !Task.isCancelled else {
                return
            }
            self.store(icon, for: url)
        }
        lookups[url] = task
        await task.value
        if lookups[url] == task {
            lookups[url] = nil
        }
    }

    private func store(_ icon: ProjectIcon?, for url: URL) {
        let fitted = icon.map { Fitted(icon: $0, fit: ProjectIconFit.of($0.image)) }
        let changed = cache.peek(url) != .some(fitted)
        cache.insert(fitted, for: url)
        if changed {
            revision += 1
        }
    }
}
