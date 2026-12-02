import Foundation

/// Reads one session transcript for the Chat view (CHATVIEW; ADR 2026-12-02 chat view reads one session's content):
/// the items, then every change while the stream is open. Content is read only while a stream is open, and nothing
/// is ever written. Images and long tool results are read again on demand by their reference.
public protocol ChatTranscriptReading: Sendable {
    /// Starts reading `file` (closing any file opened before) and returns its events: first a `reset` delta of the
    /// newest items, then a `reset` with all of them, then live deltas.
    func open(_ file: URL) async -> AsyncStream<ChatTranscriptEvent>
    /// The image's encoded bytes (PNG, JPEG, …) read again from the open file.
    func imageData(_ image: ChatImageRef) async throws(ChatTranscriptError) -> Data
    /// A tool result's whole text read again from the open file.
    func toolResultText(_ result: ChatContentRef) async throws(ChatTranscriptError) -> String
    /// A tool call's whole input, pretty-printed JSON made from that one `tool_use` block, read again from the open
    /// file.
    func toolInputText(_ input: ChatContentRef) async throws(ChatTranscriptError) -> String
    /// Stops watching and ends the stream.
    func close() async
}
