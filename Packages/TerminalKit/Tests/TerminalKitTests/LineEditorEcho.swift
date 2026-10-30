/// A zsh-ZLE-like line editor for tests: consumes the bytes the terminal sent to the pty and returns what the shell
/// would echo back. Printable UTF-8 is appended and echoed; DEL (0x7F) removes the last character and echoes
/// `BS ESC[K` (cursor left, erase to end of line), as ZLE does for a width-1 character. Other bytes are ignored.
struct LineEditorEcho {
    private(set) var line: [Character] = []
    private var pending: [UInt8] = []

    static let delete: UInt8 = 0x7F
    static let eraseBack = "\u{8}\u{1B}[K"
    private static let firstPrintable: UInt8 = 0x20

    mutating func consume(_ bytes: [UInt8]) -> String {
        var echo = ""
        for byte in bytes {
            if byte == Self.delete {
                flush(into: &echo)
                if !line.isEmpty {
                    line.removeLast()
                    echo += Self.eraseBack
                }
            } else if byte >= Self.firstPrintable {
                pending.append(byte)
            }
        }
        flush(into: &echo)
        return echo
    }

    private mutating func flush(into echo: inout String) {
        guard !pending.isEmpty else {
            return
        }
        let text = String(decoding: pending, as: UTF8.self)
        pending = []
        line.append(contentsOf: text)
        echo += text
    }
}
