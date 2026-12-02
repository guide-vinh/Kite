import CoreKit
import Foundation
@testable import Kite
import os

/// `ChatTranscriptReading` over invented content: `open` returns a stream the test feeds (`send`, `finish`); images,
/// inputs and results come from preset dictionaries. Records the files opened and the closes.
final class FakeChatTranscriptReader: ChatTranscriptReading {
    private struct State {
        var opened: [URL] = []
        var closes = 0
        var continuation: AsyncStream<ChatTranscriptEvent>.Continuation?
        var images: [ChatContentRef: Data] = [:]
        var inputs: [ChatContentRef: String] = [:]
        var results: [ChatContentRef: String] = [:]
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    var opened: [URL] {
        state.withLock(\.opened)
    }

    var closes: Int {
        state.withLock(\.closes)
    }

    var isStreaming: Bool {
        state.withLock { $0.continuation != nil }
    }

    func setImage(_ data: Data, at ref: ChatContentRef) {
        state.withLock { $0.images[ref] = data }
    }

    func setInput(_ text: String, at ref: ChatContentRef) {
        state.withLock { $0.inputs[ref] = text }
    }

    func setResult(_ text: String, at ref: ChatContentRef) {
        state.withLock { $0.results[ref] = text }
    }

    func send(_ event: ChatTranscriptEvent) {
        _ = state.withLock { $0.continuation }?.yield(event)
    }

    func open(_ file: URL) async -> AsyncStream<ChatTranscriptEvent> {
        let (stream, continuation) = AsyncStream.makeStream(of: ChatTranscriptEvent.self)
        let old = state.withLock { state in
            state.opened.append(file)
            defer { state.continuation = continuation }
            return state.continuation
        }
        old?.finish()
        return stream
    }

    func imageData(_ image: ChatImageRef) async throws(ChatTranscriptError) -> Data {
        guard let data = state.withLock({ $0.images[image.location] }) else {
            throw .contentUnavailable
        }
        return data
    }

    func toolResultText(_ result: ChatContentRef) async throws(ChatTranscriptError) -> String {
        guard let text = state.withLock({ $0.results[result] }) else {
            throw .contentUnavailable
        }
        return text
    }

    func toolInputText(_ input: ChatContentRef) async throws(ChatTranscriptError) -> String {
        guard let text = state.withLock({ $0.inputs[input] }) else {
            throw .contentUnavailable
        }
        return text
    }

    func close() async {
        let continuation = state.withLock { state in
            state.closes += 1
            defer { state.continuation = nil }
            return state.continuation
        }
        continuation?.finish()
    }
}
