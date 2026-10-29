/// Lifecycle milestones of one watch session, observable by tests through `FSEventsFileWatcher`.
enum WatcherLifecycleEvent: Sendable, Equatable {
    /// The FSEventStream was created and started.
    case started
    /// The FSEventStream was stopped, invalidated and released; the stream was finished.
    case stopped
    /// The session object itself was deallocated (every retain, including the FSEvents context, balanced).
    case deallocated
}
