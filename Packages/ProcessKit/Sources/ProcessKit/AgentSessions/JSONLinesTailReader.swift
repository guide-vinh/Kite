import Foundation

/// Reads the tail of a JSON Lines file, growing it until it holds what the caller needs (step 52): it starts at
/// `initialBytes` and doubles up to `maxBytes`, or stops at the start of the file. Only the tail is read.
struct JSONLinesTailReader: Sendable {
    let fileReader: any AgentSessionFileReading
    var initialBytes = ProcessKitLimits.agentTranscriptInitialTailBytes
    var maxBytes = ProcessKitLimits.agentTranscriptMaxTailBytes

    struct Result<Entry: Decodable> {
        let decoding: JSONLinesDecoding<Entry>
        let bytesRead: Int
    }

    /// `isEnough` is asked after each read; the last read's lines are returned either way.
    func read<Entry: Decodable>(
        _ file: URL, as _: Entry.Type, until isEnough: ([Entry]) -> Bool
    ) throws(AgentSessionFactsError) -> Result<Entry> {
        var size = min(initialBytes, maxBytes)
        while true {
            let tail = try fileReader.tail(of: file, maxBytes: size)
            let decoding = JSONLinesDecoding<Entry>(tail.data, dropsFirstLine: !tail.startsAtBeginning)
            if isEnough(decoding.entries) || tail.startsAtBeginning || size >= maxBytes {
                return Result(decoding: decoding, bytesRead: tail.data.count)
            }
            size = min(size * 2, maxBytes)
        }
    }
}
