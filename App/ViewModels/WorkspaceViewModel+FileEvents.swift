import CoreKit
import Foundation

/// The project's file system events and the app coming back: what the git panel, the tree and the editor tabs pick up.
extension WorkspaceViewModel {
    /// Applies one file system event: the git panel refreshes on any change (including changes at the repository
    /// root when `.git` is a file), the tree lists again only the affected loaded folders.
    func handle(_ event: FileChangeEvent) async {
        git.requestRefresh()
        fileIndex.apply(event) // Queued off the main actor; the tree does not wait for it.
        run.handle(event) // A changed manifest detects the tasks again (debounced).
        services.projectIcons?.handle(event, root: project.url) // A changed icon place: the rail's icon (debounced).
        await tree.handle(event)
        await editorTabs.handle(event)
    }

    /// The app became active: changes made while it was in the background are picked up (version control status
    /// and the files open in the editor tabs). Returns the tabs' check (awaited by tests).
    @discardableResult
    func applicationDidBecomeActive() -> Task<Void, Never> {
        git.requestRefresh()
        return Task { [editorTabs] in
            await editorTabs.checkDiskOfAllTabs()
        }
    }

    func startWatching() async -> AsyncStream<FileChangeEvent>? {
        do throws(FileSystemError) {
            return try await services.watcher.events(for: project.url, debounce: Timing.fileEventDebounce)
        } catch {
            services.logger.error("File watching could not start; the tree works without live updates")
            errors.report(WatchFailure(root: project.url, error: error))
            return nil
        }
    }

    /// The banner's Retry (FR-TREE-10): starts the watcher again. If it fails again the banner stays (reported again);
    /// if it starts, the banner goes, the new stream's events are applied until `close()`, and everything catches up
    /// with changes made while nothing watched: the event a watcher sends after dropping events (`requiresRescan`), so
    /// the tree lists every loaded folder again, the version control status refreshes, the Quick Open index rebuilds
    /// and
    /// the open files check the disk. Returns the catch-up (awaited by tests); `nil` when the watcher failed again.
    @discardableResult
    func retryWatching() async -> Task<Void, Never>? {
        guard let events = await startWatching() else {
            return nil
        }
        errors.watchRecovered()
        retriedWatchTask?.cancel()
        retriedWatchTask = Task { [weak self] in
            await self?.consume(events)
        }
        let unwatched = FileChangeEvent(directories: [], gitMetadataChanged: true, requiresRescan: true)
        return Task { [weak self] in
            await self?.handle(unwatched)
        }
    }

    /// The banner's text in the view's language (`bundle`, `locale`): a watcher failure is worded at display time (its
    /// path kept on one line, `WatchFailure.bannerText`), any other error and the settings error in `locale`'s
    /// language too; `nil` without one.
    func bannerMessage(bundle: Bundle = .main, locale: Locale = .current) -> String? {
        if let failure = errors.watchFailure {
            return failure.bannerText(bundle: bundle, locale: locale)
        }
        return errors.message(locale: locale) ?? settingsErrors.message(locale: locale)
    }

    /// Applies `events` in order until the stream ends; those that arrive while one is applied are applied together.
    func consume(_ events: AsyncStream<FileChangeEvent>) async {
        let backlog = FileEventBacklog()
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                for await event in events {
                    await backlog.add(event)
                }
                await backlog.finish()
            }
            group.addTask {
                for await _ in backlog.arrivals {
                    if let event = await backlog.take() {
                        await self.handle(event)
                    }
                }
            }
        }
    }
}
