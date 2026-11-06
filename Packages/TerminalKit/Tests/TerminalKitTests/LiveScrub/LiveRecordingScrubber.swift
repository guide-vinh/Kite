/// Scrubs a live (version 2) recording before it may leave the raw folder (brief T16 B1), reusing the ideas of
/// `TermRecordingScrubber` (a secret list, the concatenated stream) for recordings nobody scripted:
///
/// - The output stream and the input stream are each scrubbed as one concatenated stream and cut back into their
///   events (`LiveScrubRewriter`); the header `version` is scrubbed the same way.
/// - Replaced: given secrets, mail addresses, user folder names in paths, tokens and keys, long mixed runs
///   (`LiveScrubFinder`). Placeholders keep screen columns.
/// - Structure check: the parser's non-print actions of each stream must be equal before and after
///   (`RecordingStructure`), else `structureChanged`; then `verify`. Nothing is returned on any error.
/// - Scrubbing is idempotent: scrubbing a scrubbed recording changes nothing.
struct LiveRecordingScrubber: Sendable {
    let finder: LiveScrubFinder

    init(secrets: [String]) {
        finder = LiveScrubFinder(secrets: secrets)
    }

    func scrub(_ recording: TermRecording) throws -> TermRecording {
        var scrubbed = recording
        scrubbed.events = Self.untilStable(recording.events) { rewrite(rewrite($0, field: .output), field: .input) }
        scrubbed.version = String(decoding: Self.untilStable(Array(recording.version.utf8), rewrite), as: UTF8.self)
        try requireSameStructure(recording.outputBytes, scrubbed.outputBytes, field: .output)
        try requireSameStructure(recording.inputBytes, scrubbed.inputBytes, field: .input)
        try verify(scrubbed)
        return scrubbed
    }

    /// Throws `unscrubbed` when any secret or pattern is still present (as text other than placeholders) in the
    /// output, the input or the header.
    func verify(_ recording: TermRecording) throws {
        let header = [recording.program, recording.version, recording.recordedDate].joined(separator: "\n")
        let fields: [(LiveScrubError.Field, [UInt8])] = [
            (.output, recording.outputBytes),
            (.input, recording.inputBytes),
            (.header, Array(header.utf8)),
        ]
        for (field, bytes) in fields {
            let leftover = finder.matches(in: bytes).first { match in
                !bytes[match.range].allSatisfy { $0 == LiveScrubRewriter.placeholderByte }
            }
            if let leftover {
                throw LiveScrubError.unscrubbed(leftover.pattern, field)
            }
        }
    }

    /// `step` applied until the value no longer changes (at most `LiveScrubLimits.maximumPasses` times): a placeholder
    /// can join two runs into one long run, which the next pass then replaces; `verify` catches anything left.
    private static func untilStable<Value: Equatable>(_ value: Value, _ step: (Value) -> Value) -> Value {
        var current = value
        for _ in 0 ..< LiveScrubLimits.maximumPasses {
            let next = step(current)
            if next == current {
                break
            }
            current = next
        }
        return current
    }

    private func rewrite(_ bytes: [UInt8]) -> [UInt8] {
        LiveScrubRewriter.rewrite(bytes, matches: finder.matches(in: bytes))
    }

    /// `events` with the stream of `field` (output or input) scrubbed; events of that stream left empty are dropped.
    private func rewrite(_ events: [TermRecordingEvent], field: LiveScrubError.Field) -> [TermRecordingEvent] {
        let indices = events.indices.filter { Self.bytes(of: events[$0], field: field) != nil }
        let parts = indices.compactMap { Self.bytes(of: events[$0], field: field) }
        let stream = Array(parts.joined())
        let rewritten = LiveScrubRewriter.rewrite(parts: parts, matches: finder.matches(in: stream))
        var result = events
        for (index, bytes) in zip(indices, rewritten) {
            switch events[index] {
            case let .output(milliseconds, _):
                result[index] = .output(milliseconds: milliseconds, bytes: bytes)
            case let .input(milliseconds, _):
                result[index] = .input(milliseconds: milliseconds, bytes: bytes)
            case .resize:
                break
            }
        }
        return result.filter { Self.bytes(of: $0, field: field)?.isEmpty != true }
    }

    /// The bytes of an output event (`field == .output`) or an input event (`.input`), else `nil`.
    private static func bytes(of event: TermRecordingEvent, field: LiveScrubError.Field) -> [UInt8]? {
        switch (event, field) {
        case let (.output(_, bytes), .output), let (.input(_, bytes), .input):
            bytes
        default:
            nil
        }
    }

    private func requireSameStructure(_ original: [UInt8], _ scrubbed: [UInt8], field: LiveScrubError.Field) throws {
        guard RecordingStructure.signature(of: original) == RecordingStructure.signature(of: scrubbed) else {
            throw LiveScrubError.structureChanged(field)
        }
    }
}
