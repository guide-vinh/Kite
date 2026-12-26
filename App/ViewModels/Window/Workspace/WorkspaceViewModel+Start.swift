import Foundation

/// The workspace's background work: the file watcher and its events, the root's first listing and the Quick Open index,
/// the editor tabs' restore and the version control connection.
///
/// A project window owns that work for the workspace's whole lifetime (`startForLifetime()`, brief 42 Peer 4): it keeps
/// running while another project of the window is shown, so switching back lists nothing again and rebuilds no index,
/// and changes made meanwhile already reached the tree and the index. `close()` stops it. A workspace view hosted on
/// its own (tests, renders) starts it for as long as the view is shown (`start()`).
extension WorkspaceViewModel {
    /// Starts the background work once, for the workspace's lifetime; `close()` cancels it. Later calls do nothing.
    func startForLifetime() {
        guard lifetimeTask == nil else { return }
        lifetimeTask = Task { await self.run() }
    }

    /// The workspace view's start (its `.task`). When the window owns the work (`startForLifetime()`), returns at once;
    /// otherwise runs it until the calling task is cancelled (the view disappears), which ends the file event stream.
    /// A later call starts again: a new stream, the root listed again and a status refresh, reusing the services
    /// connected by the first run. A call while a run is in progress returns at once.
    func start() async {
        guard lifetimeTask == nil else { return }
        await run()
    }

    /// Watches the project, lists the root and builds the index, restores the editor tabs (first run only) and
    /// connects the version control panel once the shell environment is ready; returns when cancelled.
    private func run() async {
        guard !isRunning else { return }
        isRunning = true
        defer { isRunning = false }
        retriedWatchTask?.cancel() // This run's stream replaces one a Retry started.
        let events = await startWatching() // Suspends, never blocks: the stream is created off the main thread (LC6).
        await withTaskGroup(of: Void.self) { group in
            if let folderWatcher = services.folderWatcher { // Works also when `watcher` could not start.
                group.addTask { await self.tree.watchOpenFolders(with: folderWatcher) }
            }
            group.addTask {
                await self.tree.loadRoot()
                await self.startIndexing()
            }
            group.addTask { await self.editorTabs.restore() }
            group.addTask { await self.connectGit() }
            group.addTask { await self.services.projectIcons?.refresh(self.project.url) } // Opened: its icon again.
            if let events {
                group.addTask { await self.consume(events) }
            }
        }
    }
}
