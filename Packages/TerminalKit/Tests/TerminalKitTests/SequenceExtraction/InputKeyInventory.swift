/// The key encodings of a recording's input stream (brief T16 B3), without the typed text: printable bytes and pasted
/// bytes are only counted. Kinds:
///
/// - `c0 CR`, `c0 LF`, `c0 HT`, `c0 0x03`, `c0 DEL` — a control byte alone (Enter, Ctrl+J, Tab, Ctrl+C, Backspace);
/// - `esc CR`, `esc DEL`, `esc print` — ESC before a control or a printable byte (Option/Alt as Meta); `esc` alone;
/// - `csi <parameters> <intermediates> <final>` — e.g. `csi 13;2 u` (kitty Shift+Enter), `csi 27;2;13 ~`
///   (modifyOtherKeys Shift+Enter), `csi A`, `csi I` (focus in); SGR mouse reports are `csi < M` / `csi < m`
///   (coordinates dropped);
/// - `ss3 <final>` — `ESC O` keys (application cursor keys, F1–F4);
/// - `paste` — one bracketed paste (`CSI 200 ~` … `CSI 201 ~`); its content is counted in `pastedBytes`.
struct InputKeyInventory: Equatable, Sendable {
    var counts: [String: Int] = [:]
    /// Printable bytes typed outside pastes (UTF-8 bytes, not characters).
    var printBytes = 0
    var pastedBytes = 0

    private static let csiIntroducer = UInt8(ascii: "[")
    private static let ss3Introducer = UInt8(ascii: "O")
    private static let mouseMarker = UInt8(ascii: "<")
    private static let parameterOrIntermediate = UInt8(0x20) ... UInt8(0x3F)
    private static let finalBytes = UInt8(0x40) ... UInt8(0x7E)
    private static let pasteStart = Array("\u{1B}[200~".utf8)
    private static let pasteEnd = Array("\u{1B}[201~".utf8)

    init(_ bytes: [UInt8]) {
        var index = 0
        while index < bytes.count {
            index = consume(bytes, at: index)
        }
    }

    /// Counts the token at `index`; returns the index after it.
    private mutating func consume(_ bytes: [UInt8], at index: Int) -> Int {
        let byte = bytes[index]
        if ByteSearch.matches(Self.pasteStart, in: bytes, at: index) {
            return consumePaste(bytes, at: index + Self.pasteStart.count)
        }
        if byte == LiveScrubBytes.escape {
            return consumeEscape(bytes, at: index + 1)
        }
        if LiveScrubBytes.isControl(byte) {
            add("c0 " + Self.controlName(byte))
        } else {
            printBytes += 1
        }
        return index + 1
    }

    private mutating func consumePaste(_ bytes: [UInt8], at start: Int) -> Int {
        add("paste")
        let end = ByteSearch.endOfFirstMatch(of: Self.pasteEnd, in: bytes, from: start)
        pastedBytes += (end.map { $0 - Self.pasteEnd.count } ?? bytes.count) - start
        return end ?? bytes.count
    }

    /// The token after an ESC at `index - 1`.
    private mutating func consumeEscape(_ bytes: [UInt8], at index: Int) -> Int {
        guard index < bytes.count, bytes[index] != LiveScrubBytes.escape else {
            add("esc")
            return index
        }
        let next = bytes[index]
        if next == Self.csiIntroducer, index + 1 < bytes.count {
            return consumeCSI(bytes, at: index + 1)
        }
        if next == Self.ss3Introducer, index + 1 < bytes.count {
            add("ss3 " + String(UnicodeScalar(bytes[index + 1])))
            return index + 2
        }
        add(LiveScrubBytes.isControl(next) ? "esc " + Self.controlName(next) : "esc print")
        return index + 1
    }

    /// A CSI whose parameters start at `start`. One cut off by the end of the stream or by a byte that cannot be in
    /// a CSI counts as `csi (incomplete)`; that byte is then read as the next token.
    private mutating func consumeCSI(_ bytes: [UInt8], at start: Int) -> Int {
        var end = start
        while end < bytes.count, Self.parameterOrIntermediate.contains(bytes[end]) {
            end += 1
        }
        guard end < bytes.count, Self.finalBytes.contains(bytes[end]) else {
            add("csi (incomplete)")
            return end
        }
        let parameters = bytes[start ..< end]
        let final = String(UnicodeScalar(bytes[end]))
        if parameters.first == Self.mouseMarker {
            add("csi < " + final)
        } else {
            add(parameters.isEmpty ? "csi " + final : "csi \(String(decoding: parameters, as: UTF8.self)) \(final)")
        }
        return end + 1
    }

    private mutating func add(_ kind: String) {
        counts[kind, default: 0] += 1
    }

    private static func controlName(_ byte: UInt8) -> String {
        byte == LiveScrubBytes.delete ? "DEL" : SequenceInventory.controlName(byte)
    }
}
