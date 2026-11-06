import Foundation

/// Reads `.termrec` version 1 and 2 text strictly: every deviation from the format is a typed `TermRecordingError`.
///
/// One final line break after `end` is part of the format; anything else after `end` (also an empty line) is
/// trailing content.
struct TermRecordingDecoder {
    private static let dateLength = 10
    private static let dateSeparatorOffsets: Set<Int> = [4, 7]

    private let lines: [String]
    private var index = 0
    private var formatVersion = TermRecording.version1

    static func decode(_ text: String) throws -> TermRecording {
        var decoder = TermRecordingDecoder(text: text)
        return try decoder.decodeRecording()
    }

    private init(text: String) {
        var lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        if lines.last == "" {
            lines.removeLast()
        }
        self.lines = lines
    }

    /// The 1-based number of the line `index` points at.
    private var lineNumber: Int {
        index + 1
    }

    private mutating func decodeRecording() throws -> TermRecording {
        try decodeMagic()
        let program = try headerValue("program")
        let version = try headerValue("version")
        let sizeLine = lineNumber
        guard let size = try TermRecordingSize(text: headerValue("size")) else {
            throw TermRecordingError.badSize(line: sizeLine)
        }
        let dateLine = lineNumber
        let recordedDate = try headerValue("recorded")
        guard Self.isDate(recordedDate) else {
            throw TermRecordingError.badDate(line: dateLine)
        }
        guard index < lines.count, lines[index] == "events" else {
            throw TermRecordingError.missingHeaderLine(expected: "events", line: lineNumber)
        }
        index += 1
        let events = try decodeEvents()
        return TermRecording(
            program: program,
            version: version,
            size: size,
            recordedDate: recordedDate,
            events: events,
            formatVersion: formatVersion
        )
    }

    private mutating func decodeMagic() throws {
        let fields = lines.first?.split(separator: " ", omittingEmptySubsequences: false) ?? []
        guard fields.first == Substring(TermRecording.magic) else {
            throw TermRecordingError.badMagic
        }
        let versionText = fields.dropFirst().joined(separator: " ")
        guard let version = TermRecording.supportedVersions.first(where: { String($0) == versionText }) else {
            throw TermRecordingError.unsupportedVersion(versionText)
        }
        formatVersion = version
        index = 1
    }

    /// The value of the header line `key` at the current position (`key value`).
    private mutating func headerValue(_ key: String) throws -> String {
        let prefix = key + " "
        guard index < lines.count, lines[index].hasPrefix(prefix) else {
            throw TermRecordingError.missingHeaderLine(expected: key, line: lineNumber)
        }
        defer { index += 1 }
        return String(lines[index].dropFirst(prefix.count))
    }

    private mutating func decodeEvents() throws -> [TermRecordingEvent] {
        var events: [TermRecordingEvent] = []
        var previousTime = 0
        while index < lines.count, lines[index] != "end" {
            let event = try Self.decodeEvent(lines[index], line: lineNumber, formatVersion: formatVersion)
            guard event.milliseconds >= previousTime else {
                throw TermRecordingError.decreasingTime(line: lineNumber)
            }
            previousTime = event.milliseconds
            events.append(event)
            index += 1
        }
        guard index < lines.count else {
            throw TermRecordingError.missingEnd
        }
        guard index == lines.count - 1 else {
            throw TermRecordingError.trailingContent(line: lineNumber + 1)
        }
        return events
    }

    private static func decodeEvent(_ text: String, line: Int, formatVersion: Int) throws -> TermRecordingEvent {
        let fields = text.split(separator: " ", omittingEmptySubsequences: false)
        guard let kind = fields.first, kind == "o" || kind == "r" || kind == "i" else {
            throw TermRecordingError.unknownEventKind(line: line)
        }
        guard kind != "i" || formatVersion >= TermRecording.version2 else {
            throw TermRecordingError.inputInVersion1(line: line)
        }
        guard fields.count == 3, let milliseconds = Int(fields[1]), milliseconds >= 0 else {
            throw TermRecordingError.malformedEvent(line: line)
        }
        let payload = fields[2]
        if kind == "r" {
            guard let size = TermRecordingSize(text: payload) else {
                throw TermRecordingError.badSize(line: line)
            }
            return .resize(milliseconds: milliseconds, size: size)
        }
        guard !payload.isEmpty else {
            throw kind == "i" ? TermRecordingError.emptyInput(line: line) : TermRecordingError.emptyOutput(line: line)
        }
        guard let data = Data(base64Encoded: String(payload)), !data.isEmpty else {
            throw TermRecordingError.badBase64(line: line)
        }
        return kind == "i"
            ? .input(milliseconds: milliseconds, bytes: Array(data))
            : .output(milliseconds: milliseconds, bytes: Array(data))
    }

    /// `YYYY-MM-DD`: ten characters, ASCII digits except the two dashes.
    private static func isDate(_ text: String) -> Bool {
        let characters = Array(text)
        guard characters.count == dateLength else {
            return false
        }
        return characters.enumerated().allSatisfy { offset, character in
            dateSeparatorOffsets.contains(offset) ? character == "-" : character.isASCII && character.isNumber
        }
    }
}
