/// The FSEventStream context object: forwards raw event batches from the FSEvents callback into an
/// `AsyncStream`. Immutable and `Sendable`; retained by the stream through the context callbacks.
final class RawEventSink: Sendable {
    let continuation: AsyncStream<[RawFileEvent]>.Continuation

    init(continuation: AsyncStream<[RawFileEvent]>.Continuation) {
        self.continuation = continuation
    }
}
