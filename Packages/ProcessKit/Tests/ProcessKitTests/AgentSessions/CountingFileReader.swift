import Foundation
import os
@testable import ProcessKit

/// The live file reader, counting the tail and head reads and keeping the largest tail asked for.
final class CountingFileReader: AgentSessionFileReading {
    private struct Counts {
        var tails = 0
        var heads = 0
        var largestTail = 0
    }

    private let live = FileHandleAgentSessionFileReader()
    private let counts = OSAllocatedUnfairLock(initialState: Counts())

    var tailReads: Int {
        counts.withLock { $0.tails }
    }

    var headReads: Int {
        counts.withLock { $0.heads }
    }

    var largestTail: Int {
        counts.withLock { $0.largestTail }
    }

    func stamp(of file: URL) throws(AgentSessionFactsError) -> AgentFileStamp {
        try live.stamp(of: file)
    }

    func head(of file: URL, maxBytes: Int) throws(AgentSessionFactsError) -> Data {
        counts.withLock { $0.heads += 1 }
        return try live.head(of: file, maxBytes: maxBytes)
    }

    func tail(of file: URL, maxBytes: Int) throws(AgentSessionFactsError) -> AgentFileTail {
        counts.withLock {
            $0.tails += 1
            $0.largestTail = max($0.largestTail, maxBytes)
        }
        return try live.tail(of: file, maxBytes: maxBytes)
    }

    func contents(ofDirectory directory: URL, limit: Int) throws(AgentSessionFactsError) -> [URL] {
        try live.contents(ofDirectory: directory, limit: limit)
    }
}
