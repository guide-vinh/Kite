import Foundation
import TerminalCore

/// A readable, sorted, de-duplicated list of the sequence kinds in an action list, one per line. Format:
///
/// - `print` — printable text was seen.
/// - `c0 CR`, `c0 LF`, … — C0 controls by name (`c0 0x1c` for ones without a short name).
/// - `esc <intermediates> <final>` — e.g. `esc =`, `esc ( B`.
/// - `csi [marker] [intermediates] <final>` — e.g. `csi H`. Mode sets/resets list each mode: `csi ? h 1049`. SGR lists
///   each selector: `csi m 1`, `csi m 38;5`, `csi m 4:3` (colour arguments are dropped); `csi m` alone has no
///   parameters. Queries and reports keep all parameters: finals `c n p q t u`, and `m` with a private marker or an
///   intermediate (key-modifier settings and queries), e.g. `csi n 6`, `csi ? $ p 2026`, `csi > m 4;2`.
/// - `osc <number>`, or `osc <number> ?` for a query; `dcs [marker] [intermediates] <final>`.
///
/// Bytes are shown as ASCII; a space intermediate is `SP`.
enum SequenceInventory {
    private static let controlNames: [UInt8: String] = [
        0x00: "NUL", 0x05: "ENQ", 0x07: "BEL", 0x08: "BS", 0x09: "HT", 0x0A: "LF", 0x0B: "VT", 0x0C: "FF",
        0x0D: "CR", 0x0E: "SO", 0x0F: "SI", 0x18: "CAN", 0x1A: "SUB",
    ]
    /// CSI finals whose whole parameter list is part of the kind (queries, reports, styles of one setting).
    private static let parameterizedFinals = Set("cnpqtu".utf8)
    private static let modeFinals = Set("hl".utf8)
    private static let sgrFinal = UInt8(ascii: "m")
    private static let spaceByte = UInt8(ascii: " ")

    /// The inventory lines of `actions`, sorted and unique.
    static func lines(for actions: [TerminalAction]) -> [String] {
        var kinds = Set<String>()
        for action in actions {
            kinds.formUnion(entries(for: action))
        }
        return kinds.sorted()
    }

    /// The inventory as file text: one line per kind, final line break.
    static func text(for actions: [TerminalAction]) -> String {
        lines(for: actions).map { $0 + "\n" }.joined()
    }

    /// Every kind of `actions` with the number of times it occurs (an SGR or mode list counts each selector or mode),
    /// sorted by kind.
    static func counts(for actions: [TerminalAction]) -> [(kind: String, count: Int)] {
        var counts: [String: Int] = [:]
        for action in actions {
            for entry in entries(for: action) {
                counts[entry, default: 0] += 1
            }
        }
        return counts.sorted { $0.key < $1.key }.map { (kind: $0.key, count: $0.value) }
    }

    /// The inventory name of a C0 control: `CR`, `LF`, … or `0x1c` for one without a short name.
    static func controlName(_ byte: UInt8) -> String {
        controlNames[byte] ?? hex(byte)
    }

    private static func entries(for action: TerminalAction) -> [String] {
        switch action {
        case .printRun:
            ["print"]
        case let .execute(byte):
            ["c0 " + controlName(byte)]
        case let .esc(sequence):
            [(["esc"] + sequence.intermediates.map(symbol) + [symbol(sequence.final)]).joined(separator: " ")]
        case let .csi(sequence):
            csiEntries(sequence)
        case let .osc(string):
            [oscEntry(string.payload)]
        case let .dcs(string):
            [(["dcs"] + header(string.privateMarker, string.intermediates, string.final)).joined(separator: " ")]
        }
    }

    private static func csiEntries(_ sequence: CSISequence) -> [String] {
        let kind = (["csi"] + header(sequence.privateMarker, sequence.intermediates, sequence.final))
            .joined(separator: " ")
        let parameters = sequence.parameters
        if modeFinals.contains(sequence.final), sequence.intermediates.isEmpty, !parameters.isEmpty {
            return parameters.map { "\(kind) \(parameterText($0))" }
        }
        if sequence.final == sgrFinal, sequence.privateMarker == nil, sequence.intermediates.isEmpty {
            let selectors = SGRSelectors.selectors(of: parameters)
            return selectors.isEmpty ? [kind] : selectors.map { "\(kind) \($0)" }
        }
        if parameterizedFinals.contains(sequence.final) || sequence.final == sgrFinal, !parameters.isEmpty {
            return ["\(kind) \(parameters.map(parameterText).joined(separator: ";"))"]
        }
        return [kind]
    }

    /// `osc 0`, `osc 11 ?` for a query, `osc` for a payload without a number.
    private static func oscEntry(_ payload: [UInt8]) -> String {
        let text = String(decoding: payload, as: UTF8.self)
        let parts = text.split(separator: ";", maxSplits: 1, omittingEmptySubsequences: false)
        guard let number = parts.first, !number.isEmpty, number.allSatisfy(\.isASCII), Int(number) != nil else {
            return "osc"
        }
        return parts.count > 1 && parts[1] == "?" ? "osc \(number) ?" : "osc \(number)"
    }

    private static func header(_ marker: UInt8?, _ intermediates: [UInt8], _ final: UInt8) -> [String] {
        [marker].compactMap(\.self).map(symbol) + intermediates.map(symbol) + [symbol(final)]
    }

    /// `value` or `value:sub:sub`; an empty value or sub-parameter is shown empty.
    static func parameterText(_ parameter: CSIParameter) -> String {
        ([parameter.value] + parameter.subParameters).map { $0.map(String.init) ?? "" }.joined(separator: ":")
    }

    private static func symbol(_ byte: UInt8) -> String {
        byte == spaceByte ? "SP" : String(UnicodeScalar(byte))
    }

    private static func hex(_ byte: UInt8) -> String {
        String(format: "0x%02x", byte)
    }
}
