/// Screen fuzz inputs (brief T4 round B item 9): steps that mix the T3 grammar inputs with resizes and the round B
/// sequences — alternate screen 47/1047/1048/1049, DECSTBM with random margins, DECOM, charsets and SO/SI, RIS,
/// DECSTR, tab set/clear, save/restore — plus text heavy in combining marks to stress the cluster table, and the T6
/// sequences (SGR in every form, ED 3, long LF runs; `ScreenGrammarGenerator+SGR`), and the T7 modes, queries and
/// marked OSC/DCS strings (`ScreenGrammarGenerator+Replies`), and the T7 round B OSCs and title stack
/// (`ScreenGrammarGenerator+OSC`). All randomness comes from the
/// wrapped `GrammarInputGenerator`, so a seed replays the whole input.
struct ScreenGrammarGenerator {
    enum Constants {
        static let maxSteps = 12
        /// Resizes stay within 1 … `maxResizeColumns` × 1 … `maxResizeRows`.
        static let maxResizeColumns = 200
        static let maxResizeRows = 60
        /// Margins and positions reach a little past the largest resize, to hit the clamps.
        static let maxPosition = 70
        static let maxRepeat = 12
        static let maxMarks = 12
    }

    /// The C0 controls the screen implements.
    static let controls = [
        ScreenInput.lf,
        ScreenInput.cr,
        ScreenInput.bs,
        ScreenInput.ht,
        ScreenInput.so,
        ScreenInput.si,
    ]

    var grammar: GrammarInputGenerator

    init(seed: UInt64) {
        grammar = GrammarInputGenerator(seed: seed)
    }

    mutating func makeSteps() -> [ScreenFuzzStep] {
        (0 ..< grammar.int(1 ... Constants.maxSteps)).map { _ in step() }
    }

    private mutating func step() -> ScreenFuzzStep {
        switch grammar.int(0 ... 9) {
        case 0:
            .resize(
                columns: grammar.int(1 ... Constants.maxResizeColumns),
                rows: grammar.int(1 ... Constants.maxResizeRows)
            )
        case 1, 2:
            .bytes(grammar.makeInput())
        default:
            .bytes((0 ..< grammar.int(1 ... Constants.maxRepeat)).flatMap { _ in screenSequence() })
        }
    }

    private mutating func screenSequence() -> [UInt8] {
        switch grammar.int(0 ... 16) {
        case 0: alternateScreen()
        case 1: scrollRegion()
        case 2: csi(grammar.pick(["?6h", "?6l", "?7h", "?7l", "4h", "4l", "!p", "s", "u"]))
        case 3: charset()
        case 4: esc(grammar.pick(["7", "8", "D", "E", "M", "H", "c", "#8"]))
        case 5: tabs()
        case 6: csi("\(grammar.int(0 ... Constants.maxPosition));\(grammar.int(0 ... Constants.maxPosition))H")
        case 7: markedText()
        case 8: Array(grammar.pick(GrammarInputGenerator.validText).utf8)
        case 9: grammar.pick(Self.controls)
        case 10, 11: sgr()
        case 12: scrollbackSequence()
        case 13: replySequence()
        case 14, 15: oscSequence()
        default: markedString()
        }
    }
}
