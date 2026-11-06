import TerminalCore

/// The sequence extraction of one recording (brief T16 B3): the output inventory with counts
/// (`SequenceInventory.counts`), dedicated sections for the keyboard decision, the input key encodings
/// (`InputKeyInventory`) and the decision paragraph. Kinds and counts only: no printed or typed text, so `text` and
/// `decisionParagraph` may go to the console.
struct SequenceExtractionReport: Equatable, Sendable {
    /// Output kind → count.
    var output: [String: Int] = [:]
    var input = InputKeyInventory([])

    init(_ recording: TermRecording) {
        // One parser across the events (a sequence may span two reads); counts are merged per event, so memory stays
        // bounded by the largest event.
        var parser = VTParser()
        for event in recording.events {
            guard case let .output(_, bytes) = event else {
                continue
            }
            for (kind, count) in SequenceInventory.counts(for: parser.feed(bytes)) {
                output[kind, default: 0] += count
            }
        }
        input = InputKeyInventory(recording.inputBytes)
    }

    var decisionParagraph: String {
        KeyboardDecisionParagraph.make(output: output, input: input)
    }

    var text: String {
        var lines = ["Decision input", decisionParagraph, ""]
        for section in SequenceExtractionSections.all {
            lines.append(section.title)
            let kinds = output.keys.filter(section.contains).sorted()
            lines += kinds.isEmpty ? ["  (none)"] : kinds.map { "  \($0) ×\(output[$0] ?? 0)" }
        }
        lines.append("Input key encodings (\(input.printBytes) printable bytes, \(input.pastedBytes) pasted bytes)")
        lines += input.counts.keys.sorted().map { "  \($0) ×\(input.counts[$0] ?? 0)" }
        lines.append("Output inventory")
        lines += output.keys.sorted().map { "  \($0) ×\(output[$0] ?? 0)" }
        return lines.joined(separator: "\n") + "\n"
    }
}
