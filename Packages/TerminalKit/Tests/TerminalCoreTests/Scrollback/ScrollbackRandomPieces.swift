@testable import TerminalCore

/// Random input pieces for `ScrollbackLineStorageTests`: text of every scalar width (ASCII, Latin-1, Vietnamese,
/// CJK wide, emoji, combining clusters), SGR with every colour kind, underline styles and attributes, OSC 8 links
/// opened and closed.
enum ScrollbackRandomPieces {
    private static let texts = [
        "a", "Zq", " ", "caf\u{E9}", "\u{FF}", "ặ", "Việt", "中", "文字", "😀", "e\u{301}", "a\u{323}\u{302}", "x  y",
    ]
    private static let attributes = ["1", "2", "3", "5", "7", "8", "9", "53", "22", "27"]
    private static let underlines = ["4", "4:2", "4:3", "4:4", "4:5", "24", "21"]
    private static let uris = ["https://a.invalid/", "https://b.invalid/x", "file:///tmp/k"]

    static func piece(_ random: inout SplitMix64) -> [UInt8] {
        switch random.next() % 6 {
        case 0:
            ScreenInput.csi(color(&random, foreground: true) + "m")
        case 1:
            ScreenInput.csi(color(&random, foreground: false) + "m")
        case 2:
            ScreenInput.csi(pick(attributes, &random) + ";" + pick(underlines, &random) + ";58;5;"
                + String(random.next() % 256) + "m")
        case 3:
            OSCInput.st("8;;" + (random.next() % 2 == 0 ? pick(uris, &random) : ""))
        default:
            ScreenInput.text(pick(texts, &random))
        }
    }

    private static func color(_ random: inout SplitMix64, foreground: Bool) -> String {
        let base = foreground ? "38" : "48"
        switch random.next() % 4 {
        case 0:
            return foreground ? "39" : "49"
        case 1:
            return base + ";5;" + String(random.next() % 256)
        case 2:
            return String((foreground ? 30 : 40) + Int(random.next() % 8))
        default:
            let value = random.next()
            return base + ";2;\(value % 256);\((value >> 8) % 256);\((value >> 16) % 256)"
        }
    }

    private static func pick(_ values: [String], _ random: inout SplitMix64) -> String {
        values[Int(random.next() % UInt64(values.count))]
    }
}
