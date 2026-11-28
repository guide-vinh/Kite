import Foundation

/// `HubHandoffWriting` over `FileManager` (G9), off the main actor. The write uses `.withoutOverwriting`, so a file
/// that appeared after `freeFile` is left as it is and the write fails (`HubHandoffError.fileExists`).
struct FileManagerHubHandoffWriter: HubHandoffWriting {
    func freeFile(in hub: URL, created: Date, project: String) async throws(HubHandoffError) -> URL {
        let folder = HubHandoffFileName.folder(in: hub)
        for attempt in 1 ... Limits.hubHandoffNameAttempts {
            let name = HubHandoffFileName.name(created: created, project: project, attempt: attempt)
            let file = folder.appending(path: name, directoryHint: .notDirectory)
            if !Self.hasEntry(at: file) {
                return file
            }
        }
        throw .noFreeName(folder: folder.path(percentEncoded: false))
    }

    func write(_ text: String, to file: URL) async throws(HubHandoffError) {
        let folder = file.deletingLastPathComponent()
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            // process-language: system text
            throw .writeFailed(path: folder.path(percentEncoded: false), reason: error.localizedDescription)
        }
        do {
            try Data(text.utf8).write(to: file, options: [.withoutOverwriting])
        } catch let error as CocoaError where error.code == .fileWriteFileExists {
            throw .fileExists(path: file.path(percentEncoded: false))
        } catch {
            // process-language: system text
            throw .writeFailed(path: file.path(percentEncoded: false), reason: error.localizedDescription)
        }
    }

    /// Whether anything has the path: `attributesOfItem` does not follow a symbolic link at the end, so a link whose
    /// target is gone counts too (`fileExists` would say no).
    private static func hasEntry(at file: URL) -> Bool {
        do {
            _ = try FileManager.default.attributesOfItem(atPath: file.path(percentEncoded: false))
            return true
        } catch {
            return false // No entry (the usual case): the name is free.
        }
    }
}
