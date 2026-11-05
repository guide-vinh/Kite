import Dispatch

/// Everything `PTYWriter` keeps under its lock.
struct PTYWriterState: Sendable {
    /// Bytes waiting for the PTY to become writable, oldest first.
    var pending = PTYPendingInput()
    /// The armed write source, while `pending` is not empty.
    var source: (any DispatchSourceWrite)?
    /// Sources created and not yet through their cancel handler. The descriptor is closed only when this is 0, so
    /// no source is ever registered on a closed (or reused) descriptor number.
    var liveSources = 0
    /// The writer's own descriptor is still open.
    var descriptorIsOpen = true
    /// `close()` ran or the PTY reported an error: the queue is dropped and later input is ignored.
    var isClosed = false
}
