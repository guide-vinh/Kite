@testable import TerminalCore

/// Renders parser actions as short readable text for fixture tables, e.g. `csi ? [25] h`, `print "ok"`,
/// `osc bel "0;title"`, `dcs [1] "$" q data "m"`.
///
/// Non-ASCII scalars are written as `\u{XXXX}` so that canonically equivalent text (NFC vs NFD) never compares
/// equal by accident: Swift `String` equality would treat them as the same.
enum ActionFormatter {
    static func format(_ actions: [TerminalAction]) -> [String] {
        actions.map(format)
    }

    static func format(_ action: TerminalAction) -> String {
        switch action {
        case let .printRun(scalars):
            "print \"\(scalars.map(scalarText).joined())\""
        case let .execute(byte):
            "execute \(hex(byte))"
        case let .esc(sequence):
            ["esc", intermediatesText(sequence.intermediates), byteText(sequence.final)]
                .compactMap(\.self).joined(separator: " ")
        case let .csi(sequence):
            [
                "csi", sequence.privateMarker.map(byteText), parametersText(sequence.parameters),
                intermediatesText(sequence.intermediates), byteText(sequence.final),
            ].compactMap(\.self).joined(separator: " ")
        case let .osc(string):
            "osc \(string.terminator == .bel ? "bel" : "st") \"\(bytesText(string.payload))\""
        case let .dcs(string):
            [
                "dcs", string.privateMarker.map(byteText), parametersText(string.parameters),
                intermediatesText(string.intermediates), byteText(string.final),
                "data \"\(bytesText(string.data))\"",
            ].compactMap(\.self).joined(separator: " ")
        }
    }

    /// `[38:2::1:2:3;5]`: parameters separated by `;`, sub-parameters by `:`, empty values left blank.
    static func parametersText(_ parameters: [CSIParameter]) -> String {
        let rendered = parameters.map { parameter in
            ([parameter.value] + parameter.subParameters).map { $0.map(String.init) ?? "" }.joined(separator: ":")
        }
        return "[\(rendered.joined(separator: ";"))]"
    }

    private static func intermediatesText(_ intermediates: [UInt8]) -> String? {
        intermediates.isEmpty ? nil : "\"\(bytesText(intermediates))\""
    }

    private static func byteText(_ byte: UInt8) -> String {
        bytesText([byte])
    }

    private static func bytesText(_ bytes: [UInt8]) -> String {
        bytes.map { byte in
            (0x20 ... 0x7E).contains(byte) ? String(UnicodeScalar(byte)) : "\\x\(hex(byte))"
        }.joined()
    }

    private static func scalarText(_ scalar: Unicode.Scalar) -> String {
        if (0x20 ... 0x7E).contains(scalar.value) {
            return String(scalar)
        }
        return "\\u{\(String(scalar.value, radix: 16, uppercase: true))}"
    }

    private static func hex(_ byte: UInt8) -> String {
        let digits = String(byte, radix: 16, uppercase: true)
        return digits.count == 1 ? "0" + digits : digits
    }
}
