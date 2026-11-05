/// Shell-like output for the reflow fuzz tests (brief T13): words, spaces, long runs, wide characters, an NFD
/// Vietnamese cluster, a ZWJ emoji, SGR colours, OSC 8 links (with and without `id=`), CR LF, blank lines and a
/// clear screen (`CSI H CSI 2J`, zsh Ctrl-L: the prompt starts again on row 0 with history in the scrollback). It
/// moves the cursor up or erases only by clearing the whole screen, so the cursor stays at the end of the content (no
/// row below it is dropped by a resize) and the scrollback is only fed by scrolling. Written by us; seeded with
/// `SplitMix64`.
struct ReflowContentGenerator {
    private typealias Config = ReflowFuzzConfiguration
    private static let wide = ["中", "文", "日", "\u{1F600}"]
    private static let vietnamese = "e\u{302}\u{301}"
    private static let family = "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}"
    private static let tokenKinds = 11

    private var random: SplitMix64
    private var isLinkOpen = false
    private var linkCount = 0

    init(seed: UInt64) {
        random = SplitMix64(seed: seed)
    }

    mutating func int(_ range: ClosedRange<Int>) -> Int {
        range.lowerBound + Int(random.next() % UInt64(range.count))
    }

    /// One input's bytes.
    mutating func makeBytes() -> [UInt8] {
        var bytes: [UInt8] = []
        for _ in 0 ..< int(Config.tokenCounts) {
            bytes += token()
        }
        return bytes
    }

    private mutating func token() -> [UInt8] {
        switch int(0 ... Self.tokenKinds - 1) {
        case 0: ScreenInput.text(letters(int(Config.wordLengths)))
        case 1: ScreenInput.text(String(repeating: " ", count: int(Config.spaceCounts)))
        case 2: ScreenInput.text(Self.wide[int(0 ... Self.wide.count - 1)])
        case 3: ScreenInput.text("x" + Self.vietnamese)
        case 4: ScreenInput.text(Self.family)
        case 5: int(0 ... 1) == 0 ? ScreenInput.csi("0m") : ScreenInput.csi("3\(int(Config.colours));1m")
        case 6: link()
        case 7: ScreenInput.crlf
        case 8: ScreenInput.text(letters(int(Config.longRunLengths)))
        case 9: ScreenInput.csi("H") + ScreenInput.csi("2J")
        default: ScreenInput.crlf + ScreenInput.crlf
        }
    }

    private mutating func link() -> [UInt8] {
        defer { isLinkOpen.toggle() }
        guard !isLinkOpen else {
            return OSCInput.st("8;;")
        }
        linkCount += 1
        let parameters = int(0 ... 1) == 0 ? "" : "id=l\(linkCount)"
        return OSCInput.st("8;\(parameters);https://example.test/\(linkCount)")
    }

    private mutating func letters(_ count: Int) -> String {
        String((0 ..< count).map { _ in Character(UnicodeScalar(UInt8(ascii: "a") + UInt8(int(0 ... 25)))) })
    }
}
