import Foundation

/// Reads the AI tools' session files with `FileManager` and a read-only `FileHandle` (step 52): a tail is one seek
/// and one bounded read, never the whole file.
struct FileHandleAgentSessionFileReader: AgentSessionFileReading {
    func stamp(of file: URL) throws(AgentSessionFactsError) -> AgentFileStamp {
        let attributes: [FileAttributeKey: Any]
        do {
            attributes = try FileManager.default.attributesOfItem(atPath: file.path(percentEncoded: false))
        } catch {
            throw Self.mapped(error)
        }
        guard attributes[.type] as? FileAttributeType == .typeRegular,
              let size = attributes[.size] as? Int,
              let modified = attributes[.modificationDate] as? Date
        else {
            throw .unreadable
        }
        return AgentFileStamp(size: size, modified: modified)
    }

    func head(of file: URL, maxBytes: Int) throws(AgentSessionFactsError) -> Data {
        try withHandle(file) { handle in
            try handle.read(upToCount: maxBytes) ?? Data()
        }
    }

    func tail(of file: URL, maxBytes: Int) throws(AgentSessionFactsError) -> AgentFileTail {
        try withHandle(file) { handle in
            let end = try handle.seekToEnd()
            let start = end > UInt64(maxBytes) ? end - UInt64(maxBytes) : 0
            try handle.seek(toOffset: start)
            let data = try handle.read(upToCount: maxBytes) ?? Data()
            return AgentFileTail(data: data, startsAtBeginning: start == 0)
        }
    }

    func contents(ofDirectory directory: URL, limit: Int) throws(AgentSessionFactsError) -> [URL] {
        do {
            let entries = try FileManager.default.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
            )
            return Array(entries.prefix(limit))
        } catch {
            throw Self.mapped(error)
        }
    }

    private func withHandle<Value>(
        _ file: URL, _ body: (FileHandle) throws -> Value
    ) throws(AgentSessionFactsError) -> Value {
        do {
            let handle = try FileHandle(forReadingFrom: file)
            defer {
                // `try?`: closing a read-only handle can only fail on an already-closed handle; nothing to report.
                try? handle.close()
            }
            return try body(handle)
        } catch {
            throw Self.mapped(error)
        }
    }

    /// A missing file or folder is `.missing`; any other failure is `.unreadable`.
    private static func mapped(_ error: any Error) -> AgentSessionFactsError {
        let nsError = error as NSError
        let missingCocoa = [NSFileNoSuchFileError, NSFileReadNoSuchFileError]
        if nsError.domain == NSCocoaErrorDomain, missingCocoa.contains(nsError.code) {
            return .missing
        }
        if nsError.domain == NSPOSIXErrorDomain, nsError.code == Int(ENOENT) {
            return .missing
        }
        return .unreadable
    }
}
