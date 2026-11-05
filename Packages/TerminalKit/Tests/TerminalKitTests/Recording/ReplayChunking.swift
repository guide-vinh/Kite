/// How `TermRecordingReplayer` cuts the output stream into `feed` calls. Every choice is deterministic. Resize
/// events always split the stream, so a resize is delivered between the same bytes whatever the chunking.
enum ReplayChunking: Sendable, Equatable, CustomStringConvertible {
    /// One feed per recorded read.
    case asRecorded
    /// One feed for all output between two resizes.
    case whole
    /// One feed per byte.
    case byteAtATime
    /// Feeds of these sizes, cycled (sizes below 1 count as 1).
    case fixedSizes([Int])

    var description: String {
        switch self {
        case .asRecorded: "as recorded"
        case .whole: "whole"
        case .byteAtATime: "byte at a time"
        case let .fixedSizes(sizes): "fixed sizes \(sizes)"
        }
    }

    /// `bytes` cut into feeds of this chunking (not used for `.asRecorded`, which keeps the recorded reads).
    func chunks(of bytes: [UInt8]) -> [ArraySlice<UInt8>] {
        switch self {
        case .asRecorded, .whole:
            return bytes.isEmpty ? [] : [bytes[...]]
        case .byteAtATime:
            return bytes.indices.map { bytes[$0 ... $0] }
        case let .fixedSizes(sizes):
            let schedule = sizes.isEmpty ? [1] : sizes.map { max(1, $0) }
            var chunks: [ArraySlice<UInt8>] = []
            var start = 0
            var step = 0
            while start < bytes.count {
                let end = min(bytes.count, start + schedule[step % schedule.count])
                chunks.append(bytes[start ..< end])
                start = end
                step += 1
            }
            return chunks
        }
    }
}
