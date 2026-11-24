import Foundation

/// The read-only file access of the session facts reader (a seam: tests count reads). Nothing is ever written.
protocol AgentSessionFileReading: Sendable {
    /// Size and modification date of a regular file.
    func stamp(of file: URL) throws(AgentSessionFactsError) -> AgentFileStamp
    /// At most the first `maxBytes` bytes.
    func head(of file: URL, maxBytes: Int) throws(AgentSessionFactsError) -> Data
    /// At most the last `maxBytes` bytes.
    func tail(of file: URL, maxBytes: Int) throws(AgentSessionFactsError) -> AgentFileTail
    /// At most `limit` entries of `directory` (files and folders), in no particular order.
    func contents(ofDirectory directory: URL, limit: Int) throws(AgentSessionFactsError) -> [URL]
}

extension AgentSessionFileReading {
    /// The whole file, refused when it is bigger than `maxBytes`.
    func contents(of file: URL, maxBytes: Int) throws(AgentSessionFactsError) -> Data {
        guard try stamp(of: file).size <= maxBytes else {
            throw .tooLarge
        }
        return try head(of: file, maxBytes: maxBytes)
    }
}
