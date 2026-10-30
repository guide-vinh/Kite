import CoreKit
import Foundation
import os

/// `TextFileServicing` backed by POSIX calls and `FileManager`. Disk work runs off the caller's actor
/// (`@concurrent`). File contents are never logged; paths only with `.private`.
public struct FileManagerTextFileService: TextFileServicing {
    private let logger: Logger

    public init(loggerFactory: LoggerFactory) {
        logger = loggerFactory.logger(for: .fileSystemKit)
    }

    @concurrent
    public func load(_ url: URL, limits: TextFileLimits) async throws(TextFileError) -> TextFileLoadResult {
        let path = url.path(percentEncoded: false)
        do throws(TextFileError) {
            let status = try status(of: url, displayPath: path, fallback: TextFileError.unreadable)
            guard !status.isDirectory else {
                throw .isDirectory(path: path)
            }
            guard status.size <= limits.maxLoadableSize else {
                return .tooLarge(size: status.size)
            }
            let data = try contents(of: url, displayPath: path)
            switch TextFileDecoder.decode(data) {
            case .binary:
                return .binary(size: Int64(data.count))
            case let .text(text, format):
                let snapshot = TextDocumentSnapshot(
                    url: url,
                    text: text,
                    format: format,
                    fingerprint: status.fingerprint,
                    readOnlyReason: readOnlyReason(size: status.size, path: path, limits: limits)
                )
                return .text(snapshot)
            }
        } catch {
            logger.error("Load failed for \(path, privacy: .private): \(String(describing: error), privacy: .private)")
            throw error
        }
    }

    @concurrent
    public func save(
        _ text: String,
        to url: URL,
        format: TextFileFormat
    ) async throws(TextFileError) -> FileFingerprint {
        let path = url.path(percentEncoded: false)
        do throws(TextFileError) {
            let target = url.resolvingSymlinksInPath()
            let status = try status(of: target, displayPath: path, fallback: TextFileError.writeFailed)
            guard !status.isDirectory else {
                throw .isDirectory(path: path)
            }
            let stored = LineEndingConverter.denormalize(text, to: format.lineEnding)
            let data = TextFileEncoder.encode(
                stored,
                encoding: format.encoding,
                hasByteOrderMark: format.hasByteOrderMark
            )
            try AtomicFileWriter.write(data, replacing: target, original: status, displayPath: path)
            let written = try self.status(of: target, displayPath: path, fallback: TextFileError.writeFailed)
            return written.fingerprint
        } catch {
            logger.error("Save failed for \(path, privacy: .private): \(String(describing: error), privacy: .private)")
            throw error
        }
    }

    @concurrent
    public func fingerprint(of url: URL) async throws(TextFileError) -> FileFingerprint? {
        let path = url.path(percentEncoded: false)
        do {
            return try FileStatus.read(atPath: path).fingerprint
        } catch {
            if error.code == .ENOENT || error.code == .ENOTDIR {
                return nil
            }
            throw TextFileErrorMapping.map(error, path: path, fallback: TextFileError.unreadable)
        }
    }

    private func status(
        of url: URL,
        displayPath: String,
        fallback: (String) -> TextFileError
    ) throws(TextFileError) -> FileStatus {
        do {
            return try FileStatus.read(atPath: url.path(percentEncoded: false))
        } catch {
            throw TextFileErrorMapping.map(error, path: displayPath, fallback: fallback)
        }
    }

    private func contents(of url: URL, displayPath: String) throws(TextFileError) -> Data {
        do {
            return try Data(contentsOf: url)
        } catch {
            throw TextFileErrorMapping.map(error, path: displayPath, fallback: TextFileError.unreadable)
        }
    }

    /// Size wins over permissions: a file that is both too large and not writable reports `tooLargeToEdit`.
    private func readOnlyReason(size: Int64, path: String, limits: TextFileLimits) -> ReadOnlyReason? {
        if size > limits.maxEditableSize {
            return .tooLargeToEdit
        }
        return FileManager.default.isWritableFile(atPath: path) ? nil : .notWritable
    }
}
