import Foundation

/// OSC 52 clipboard (TE-SEQ-34, TE-SEC-01, -02, ADR 0031 D9): `OSC 52 ; Pc ; Pd`.
/// - `Pd` = `?` (read): never answered and there is no way to enable it; ignored and counted in
///   `blockedClipboardReadCount`.
/// - A write under `OSC52WritePolicy.deny` (the default): ignored and counted in `blockedClipboardWriteCount`.
/// - A write under `.allow`: only when `Pc` is empty or contains `c` (the clipboard), `Pd` is non-empty, valid base64
///   and decodes to valid UTF-8; it then becomes `TerminalHostChanges.clipboardWrite` (the last write wins).
///   Anything else is ignored.
extension TerminalScreen {
    private static let fieldSeparator = UInt8(ascii: ";")
    private static let readRequest: [UInt8] = [UInt8(ascii: "?")]
    private static let clipboardSelection = UInt8(ascii: "c")
    private static let clipboardFields = 2

    /// OSC 52 reads refused (every one).
    public var blockedClipboardReadCount: Int {
        host.blockedClipboardReadCount
    }

    /// OSC 52 writes refused by the `.deny` policy.
    public var blockedClipboardWriteCount: Int {
        host.blockedClipboardWriteCount
    }

    mutating func applyClipboard(_ command: OSCCommand) -> SequenceOutcome {
        let fields = command.argument.split(
            separator: Self.fieldSeparator,
            maxSplits: Self.clipboardFields - 1,
            omittingEmptySubsequences: false
        )
        guard fields.count == Self.clipboardFields else {
            return .ignored
        }
        let (selection, data) = (fields[0], fields[1])
        if data.elementsEqual(Self.readRequest) {
            host.blockedClipboardReadCount += 1
            return .ignored
        }
        guard host.configuration.clipboardWritePolicy == .allow else {
            host.blockedClipboardWriteCount += 1
            return .ignored
        }
        guard selection.isEmpty || selection.contains(Self.clipboardSelection), !data.isEmpty,
              let decoded = Data(base64Encoded: Data(data)),
              let text = String(data: decoded, encoding: .utf8)
        else {
            return .ignored
        }
        host.noteClipboardWrite(text)
        return .handled
    }
}
