import Foundation

/// The TE-REN-04 Vietnamese sample and the edit sequence of the incremental-redraw test and the snapshot.
enum VietnameseSample {
    /// TE-REN-04 text (NFC).
    static let nfc = "Tiếng Việt: Ẫ Ổ Ở Ệ Ự ằ ẫ ộ ữ"
    static var nfd: String {
        nfc.decomposedStringWithCanonicalMapping
    }

    static let columns = 32
    static let rows = 6

    /// Output fed step by step; after each step the incrementally redrawn bitmap must equal a full redraw. The
    /// first step writes NFC and NFD in adjacent rows (one on a coloured background); later steps rewrite one row
    /// between them, overwrite single cells and clear a row.
    static var steps: [String] {
        let clearLine = "\u{1B}[2K"
        return [
            "\(nfc)\r\n\(nfd)\r\n\u{1B}[44m\(nfc)\u{1B}[K\u{1B}[0m\r\n\(nfd)\r\n\(nfc)",
            "\u{1B}[2;1H\(clearLine)Xin chào, dòng này được viết lại",
            "\u{1B}[2;1H\(clearLine)\(nfc)",
            "\u{1B}[4;13H\u{1B}[1mỮ\u{1B}[0m",
            "\u{1B}[3;1H\(clearLine)",
            "\u{1B}[5;1H\(clearLine)\(nfd)",
        ]
    }

    /// Feeds every step: the "after-rewrite" screen of the snapshot.
    static var finalScreen: String {
        steps.joined()
    }
}
