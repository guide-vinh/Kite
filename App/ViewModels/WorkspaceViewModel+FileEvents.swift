import CoreKit
import Foundation

/// The project's file system events and the app coming back: what the git panel, the tree and the editor tabs pick up.
extension WorkspaceViewModel {
    /// Applies one file system event: the git panel refreshes on any change (including changes at the repository
    /// root when `.git` is a file), the tree lists again only the affected loaded folders.
    func handle(_ event: FileChangeEvent) async {
        git.requestRefresh()
        fileIndex.apply(event) // Queued off the main actor; the tree does not wait for it.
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

    func startWatching() -> AsyncStream<FileChangeEvent>? {
        do throws(FileSystemError) {
            return try services.watcher.events(for: project.url, debounce: Timing.fileEventDebounce)
        } catch {
            services.logger.error("File watching could not start; the tree works without live updates")
            errors.report(error)
            return nil
        }
    }

    func consume(_ events: AsyncStream<FileChangeEvent>) async {
        for await event in events {
            await handle(event)
        }
    }
}
