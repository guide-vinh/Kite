import Foundation

/// Builds reply byte strings from `ReplyByte` constants and numbers (never from program bytes).
enum TerminalReply {
    /// `ESC [` marker? parameters (decimal, `;`-separated) intermediates final.
    static func csi(marker: UInt8? = nil, _ parameters: [Int], intermediates: [UInt8] = [], final: UInt8) -> [UInt8] {
        var bytes = [ReplyByte.esc, ReplyByte.csiIntroducer]
        if let marker {
            bytes.append(marker)
        }
        bytes += joined(parameters)
        bytes += intermediates
        bytes.append(final)
        return bytes
    }

    /// `ESC P` body `ESC \`.
    static func dcs(_ body: [UInt8]) -> [UInt8] {
        [ReplyByte.esc, ReplyByte.dcsIntroducer] + body + [ReplyByte.esc, ReplyByte.stringTerminatorFinal]
    }

    /// `parameters` as decimal numbers separated by `;`.
    static func joined(_ parameters: [Int]) -> [UInt8] {
        var bytes: [UInt8] = []
        for (index, parameter) in parameters.enumerated() {
            if index > 0 {
                bytes.append(ReplyByte.separator)
            }
            bytes += decimal(parameter)
        }
        return bytes
    }

    /// The ASCII decimal digits of `value` (a `-` only for a negative value, which no caller passes).
    static func decimal(_ value: Int) -> [UInt8] {
        Array(String(value).utf8)
    }
}
