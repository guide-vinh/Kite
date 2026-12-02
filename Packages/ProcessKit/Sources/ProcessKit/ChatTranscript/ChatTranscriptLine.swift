import Foundation

/// One whole line of a transcript file (without its newline) and where it starts.
struct ChatTranscriptLine: Sendable {
    let offset: Int
    let bytes: Data
}
