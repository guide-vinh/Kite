import Foundation

/// Loads and saves text files for the editor. Disk work runs off the caller's actor.
public protocol TextFileServicing: Sendable {
    /// Reads `url`, checking its size against `limits` before reading any content.
    func load(_ url: URL, limits: TextFileLimits) async throws(TextFileError) -> TextFileLoadResult
    /// Writes `text` (\n line breaks) atomically in `format`, preserving permissions; returns the new fingerprint.
    /// A missing file throws `notFound` (creating files is not supported). When the disk copy's fingerprint, read
    /// right before writing, is not `expected` (another program changed the file), throws `changedOnDisk` and
    /// writes nothing.
    func save(
        _ text: String,
        to url: URL,
        format: TextFileFormat,
        expected: FileFingerprint
    ) async throws(TextFileError) -> FileFingerprint
    /// Writes `text` in `format` as a NEW file at `url` (Save of an open file that was deleted on disk); returns its
    /// fingerprint. Never replaces anything: when a file is already there again (another program recreated it),
    /// throws `changedOnDisk` and writes nothing. A missing folder throws `notFound`.
    func create(_ text: String, at url: URL, format: TextFileFormat) async throws(TextFileError) -> FileFingerprint
    /// `nil` when the file no longer exists.
    func fingerprint(of url: URL) async throws(TextFileError) -> FileFingerprint?
}
