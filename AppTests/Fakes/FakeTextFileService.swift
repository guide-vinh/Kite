import CoreKit
import Foundation
import os

/// `TextFileServicing` over in-memory files. URLs without a preset result load as `defaultResult` (binary by
/// default, so selections in tests that do not care about the editor still show Get Info). Loads can be held until
/// `releaseLoads()`, and every call is recorded.
final class FakeTextFileService: TextFileServicing {
    struct SaveCall: Equatable {
        let text: String
        let url: URL
        let format: TextFileFormat
        let expected: FileFingerprint
    }

    struct CreateCall: Equatable {
        let text: String
        let url: URL
        let format: TextFileFormat
    }

    private struct State {
        var results: [URL: Result<TextFileLoadResult, TextFileError>] = [:]
        var fingerprints: [URL: Result<FileFingerprint?, TextFileError>] = [:]
        var saveResult: Result<FileFingerprint, TextFileError> = .success(FakeTextFileService.fingerprint(1))
        var saves: [SaveCall] = []
        var createResult: Result<FileFingerprint, TextFileError> = .success(FakeTextFileService.fingerprint(2))
        var creates: [CreateCall] = []
        var loads: [URL] = []
        var fingerprintChecks: [URL] = []
        var heldURLs: Set<URL> = []
        var waiters: [CheckedContinuation<Void, Never>] = []
    }

    private let state = OSAllocatedUnfairLock(initialState: State())
    let defaultResult: TextFileLoadResult

    init(defaultResult: TextFileLoadResult = .binary(size: 0)) {
        self.defaultResult = defaultResult
    }

    /// A fingerprint whose size is `size` (distinct values for distinct sizes).
    static func fingerprint(_ size: Int64) -> FileFingerprint {
        FileFingerprint(
            modificationDate: Date(timeIntervalSince1970: TimeInterval(size)),
            size: size,
            fileIdentifier: 1
        )
    }

    /// A UTF-8, LF snapshot of `text` at `url`.
    static func snapshot(
        _ text: String,
        at url: URL,
        fingerprint: FileFingerprint = fingerprint(1),
        readOnlyReason: ReadOnlyReason? = nil,
        lineEnding: LineEnding = .lf
    ) -> TextDocumentSnapshot {
        TextDocumentSnapshot(
            url: url,
            text: text,
            format: TextFileFormat(encoding: .utf8, hasByteOrderMark: false, lineEnding: lineEnding),
            fingerprint: fingerprint,
            readOnlyReason: readOnlyReason
        )
    }

    func setLoad(_ result: Result<TextFileLoadResult, TextFileError>, for url: URL) {
        state.withLock { $0.results[url] = result }
    }

    /// Sets the text the file holds and the fingerprint `fingerprint(of:)` reports for it.
    func setText(_ text: String, at url: URL, fingerprint: FileFingerprint, readOnlyReason: ReadOnlyReason? = nil) {
        let snapshot = Self.snapshot(text, at: url, fingerprint: fingerprint, readOnlyReason: readOnlyReason)
        state.withLock {
            $0.results[url] = .success(.text(snapshot))
            $0.fingerprints[url] = .success(fingerprint)
        }
    }

    func setFingerprint(_ result: Result<FileFingerprint?, TextFileError>, for url: URL) {
        state.withLock { $0.fingerprints[url] = result }
    }

    func setSaveResult(_ result: Result<FileFingerprint, TextFileError>) {
        state.withLock { $0.saveResult = result }
    }

    /// Loads of `url` wait until `releaseLoads()`.
    func hold(_ url: URL) {
        state.withLock { _ = $0.heldURLs.insert(url) }
    }

    func releaseLoads() {
        let waiters = state.withLock { state in
            state.heldURLs.removeAll()
            defer { state.waiters.removeAll() }
            return state.waiters
        }
        waiters.forEach { $0.resume() }
    }

    var saves: [SaveCall] {
        state.withLock { $0.saves }
    }

    func setCreateResult(_ result: Result<FileFingerprint, TextFileError>) {
        state.withLock { $0.createResult = result }
    }

    var creates: [CreateCall] {
        state.withLock { $0.creates }
    }

    var loads: [URL] {
        state.withLock { $0.loads }
    }

    var fingerprintChecks: [URL] {
        state.withLock { $0.fingerprintChecks }
    }

    func load(_ url: URL, limits _: TextFileLimits) async throws(TextFileError) -> TextFileLoadResult {
        state.withLock { $0.loads.append(url) }
        await withCheckedContinuation { continuation in
            let resumesNow = state.withLock { state in
                guard state.heldURLs.contains(url) else {
                    return true
                }
                state.waiters.append(continuation)
                return false
            }
            if resumesNow {
                continuation.resume()
            }
        }
        let result = state.withLock { $0.results[url] } ?? .success(defaultResult)
        return try result.get()
    }

    func save(
        _ text: String,
        to url: URL,
        format: TextFileFormat,
        expected: FileFingerprint
    ) async throws(TextFileError) -> FileFingerprint {
        let result = state.withLock { state in
            state.saves.append(SaveCall(text: text, url: url, format: format, expected: expected))
            if case let .success(fingerprint) = state.saveResult {
                state.fingerprints[url] = .success(fingerprint)
            }
            return state.saveResult
        }
        return try result.get()
    }

    func create(_ text: String, at url: URL, format: TextFileFormat) async throws(TextFileError) -> FileFingerprint {
        let result = state.withLock { state in
            state.creates.append(CreateCall(text: text, url: url, format: format))
            if case let .success(fingerprint) = state.createResult {
                state.fingerprints[url] = .success(fingerprint)
            }
            return state.createResult
        }
        return try result.get()
    }

    func fingerprint(of url: URL) async throws(TextFileError) -> FileFingerprint? {
        let result = state.withLock { state in
            state.fingerprintChecks.append(url)
            return state.fingerprints[url]
        }
        return try (result ?? .success(nil)).get()
    }
}
