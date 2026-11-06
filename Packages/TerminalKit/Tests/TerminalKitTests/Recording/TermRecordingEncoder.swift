import Foundation

/// Writes a `TermRecording` as `.termrec` text of its `formatVersion` (1 or 2): the header lines in fixed order, one
/// event per line, `end`, and a final line break.
///
/// Empty-payload policy: an output or input event always carries at least one byte. The encoder leaves out such events
/// with no bytes (they carry nothing to replay), and the decoder rejects an empty payload (`emptyOutput`/`emptyInput`).
/// An input event in a version-1 recording is an error (`inputEventInVersion1Recording`).
enum TermRecordingEncoder {
    static func encode(_ recording: TermRecording) throws -> String {
        guard TermRecording.supportedVersions.contains(recording.formatVersion) else {
            throw TermRecordingError.unsupportedVersion(String(recording.formatVersion))
        }
        let hasInput = recording.events.contains {
            if case .input = $0 {
                true
            } else {
                false
            }
        }
        if hasInput, recording.formatVersion == TermRecording.version1 {
            throw TermRecordingError.inputEventInVersion1Recording
        }
        let headerValues = [
            ("program", recording.program),
            ("version", recording.version),
            ("recorded", recording.recordedDate),
        ]
        for (field, value) in headerValues where value.contains(where: \.isNewline) {
            throw TermRecordingError.newlineInHeader(field: field)
        }
        var lines = [
            "\(TermRecording.magic) \(recording.formatVersion)",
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

    /// The line of one event; `nil` for an output or input event without bytes.
    private static func line(for event: TermRecordingEvent) -> String? {
        switch event {
        case let .output(milliseconds, bytes):
            bytes.isEmpty ? nil : "o \(milliseconds) \(Data(bytes).base64EncodedString())"
        case let .resize(milliseconds, size):
            "r \(milliseconds) \(size.text)"
        case let .input(milliseconds, bytes):
            bytes.isEmpty ? nil : "i \(milliseconds) \(Data(bytes).base64EncodedString())"
        }
    }
}
