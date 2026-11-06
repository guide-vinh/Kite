import TerminalCore

/// The structure of a byte stream as TerminalCore's parser sees it (brief T16 B1): every non-print action in order —
/// C0 controls, ESC sequences, CSI with marker, parameters, intermediates and final, the OSC number and the DCS header.
/// Printed text and OSC/DCS payload text are left out, so scrubbing may change them but nothing else.
enum RecordingStructure {
    private static let oscSeparator = UInt8(ascii: ";")

    /// One entry per non-print action.
    static func signature(of bytes: [UInt8]) -> [String] {
        var parser = VTParser()
        var entries: [String] = []
        parser.feed(bytes) { action in
            if let entry = entry(for: action) {
                entries.append(entry)
            }
        }
        return entries
    }

    private static func entry(for action: TerminalAction) -> String? {
        switch action {
        case .printRun:
            nil
        case let .execute(byte):
            "c0 \(byte)"
        case let .esc(sequence):
            "esc \(sequence.intermediates) \(sequence.final)"
        case let .csi(sequence):
            "csi \(header(sequence.privateMarker, sequence.parameters, sequence.intermediates, sequence.final))"
        case let .osc(string):
            "osc \(string.payload.prefix { $0 != oscSeparator })"
        case let .dcs(string):
            "dcs \(header(string.privateMarker, string.parameters, string.intermediates, string.final))"
        }
    }

    private static func header(
        _ marker: UInt8?,
        _ parameters: [CSIParameter],
        _ intermediates: [UInt8],
        _ final: UInt8
    ) -> String {
        let parameterText = parameters.map(SequenceInventory.parameterText).joined(separator: ";")
        return "\(marker.map(String.init) ?? "-") \(parameterText) \(intermediates) \(final)"
    }
}
