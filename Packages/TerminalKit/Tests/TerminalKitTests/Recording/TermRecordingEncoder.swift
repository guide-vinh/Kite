import Foundation

/// Writes a `TermRecording` as `.termrec` version 1 text: the header lines in fixed order, one event per line, `end`,
/// and a final line break.
///
/// Empty-output policy: an output event always carries at least one byte. The encoder leaves out output events with
/// no bytes (they carry nothing to replay), and the decoder rejects an empty payload (`emptyOutput`).
enum TermRecordingEncoder {
    static func encode(_ recording: TermRecording) throws -> String {
        let headerValues = [
            ("program", recording.program),
            ("version", recording.version),
            ("recorded", recording.recordedDate),
        ]
        for (field, value) in headerValues where value.contains(where: \.isNewline) {
            throw TermRecordingError.newlineInHeader(field: field)
        }
        var lines = [
            "\(TermRecording.magic) \(TermRecording.formatVersion)",
            "program \(recording.program)",
            "version \(recording.version)",
            "size \(recording.size.text)",
            "recorded \(recording.recordedDate)",
            "events",
        ]
        lines += recording.events.compactMap(line(for:))
        lines.append("end")
        return lines.joined(separator: "\n") + "\n"
    }

    /// The line of one event; `nil` for an output event without bytes.
    private static func line(for event: TermRecordingEvent) -> String? {
        switch event {
        case let .output(milliseconds, bytes):
            bytes.isEmpty ? nil : "o \(milliseconds) \(Data(bytes).base64EncodedString())"
        case let .resize(milliseconds, size):
            "r \(milliseconds) \(size.text)"
        }
    }
}
