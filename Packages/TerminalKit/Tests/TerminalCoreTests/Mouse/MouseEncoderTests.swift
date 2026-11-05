import TerminalCore
import Testing

/// `MouseEncoder` (brief T11 A4, TE-IN-07): which events each tracking mode reports, the button codes and modifier
/// bits, both encodings and the legacy 223 limit. Expected bytes are written from xterm `ctlseqs`.
struct MouseEncoderTests {
    static func modes(_ tracking: MouseTrackingMode, _ encoding: MouseReportEncoding = .sgr) -> TerminalModes {
        var modes = TerminalModes()
        modes.mouseTracking = tracking
        modes.mouseEncoding = encoding
        return modes
    }

    static func event(
        _ kind: MouseEventKind,
        _ button: MouseButton,
        column: Int = 0,
        row: Int = 0,
        _ modifiers: MouseModifiers = []
    ) -> MouseEvent {
        MouseEvent(kind: kind, button: button, column: column, row: row, modifiers: modifiers)
    }

    /// `ESC [ < body`.
    static func sgr(_ body: String) -> [UInt8] {
        [0x1B, 0x5B, 0x3C] + Array(body.utf8)
    }

    /// `ESC [ M` + three bytes.
    static func legacy(_ code: UInt8, _ column: UInt8, _ row: UInt8) -> [UInt8] {
        [0x1B, 0x5B, 0x4D, code, column, row]
    }

    static let allKinds: [MouseEventKind] = [.press, .release, .motion, .wheel]

    @Test func trackingOffReportsNothing() {
        for kind in Self.allKinds {
            for button in MouseButton.allCases {
                for encoding in [MouseReportEncoding.sgr, .legacy] {
                    #expect(MouseEncoder.encode(Self.event(kind, button), modes: Self.modes(.off, encoding)) == nil)
                }
            }
        }
    }

    /// (tracking, kind, button, SGR bytes or nil) for an event at column 4, row 2 without modifiers.
    static let sgrTable: [(MouseTrackingMode, MouseEventKind, MouseButton, String?)] = [
        (.normal, .press, .left, "0;5;3M"), (.normal, .press, .middle, "1;5;3M"), (.normal, .press, .right, "2;5;3M"),
        (.normal, .release, .left, "0;5;3m"), (.normal, .release, .middle, "1;5;3m"),
        (.normal, .release, .right, "2;5;3m"),
        (.normal, .wheel, .wheelUp, "64;5;3M"), (.normal, .wheel, .wheelDown, "65;5;3M"),
        (.normal, .wheel, .wheelLeft, "66;5;3M"), (.normal, .wheel, .wheelRight, "67;5;3M"),
        (.normal, .motion, .left, nil), (.normal, .motion, .none, nil),
        (.buttonEvent, .press, .left, "0;5;3M"), (.buttonEvent, .motion, .left, "32;5;3M"),
        (.buttonEvent, .motion, .middle, "33;5;3M"), (.buttonEvent, .motion, .right, "34;5;3M"),
        (.buttonEvent, .motion, .none, nil), (.buttonEvent, .wheel, .wheelDown, "65;5;3M"),
        (.anyEvent, .motion, .none, "35;5;3M"), (.anyEvent, .motion, .left, "32;5;3M"),
        (.anyEvent, .release, .right, "2;5;3m"), (.anyEvent, .wheel, .wheelUp, "64;5;3M"),
        // A button that does not fit the kind is never reported.
        (.anyEvent, .press, .none, nil), (.anyEvent, .press, .wheelUp, nil), (.anyEvent, .release, .wheelDown, nil),
        (.anyEvent, .wheel, .left, nil), (.anyEvent, .wheel, .none, nil), (.anyEvent, .motion, .wheelUp, nil),
    ]

    @Test(arguments: 0 ..< sgrTable.count)
    func sgrReports(index: Int) {
        let (tracking, kind, button, body) = Self.sgrTable[index]
        let bytes = MouseEncoder.encode(Self.event(kind, button, column: 4, row: 2), modes: Self.modes(tracking))
        #expect(bytes == body.map(Self.sgr))
    }

    /// (modifiers, added bits).
    static let modifierTable: [(MouseModifiers, Int)] = [
        ([], 0), (.shift, 4), (.meta, 8), (.control, 16), ([.shift, .meta], 12), ([.shift, .meta, .control], 28),
    ]

    @Test(arguments: 0 ..< modifierTable.count)
    func modifierBitsAddToEveryKind(index: Int) {
        let (modifiers, bits) = Self.modifierTable[index]
        let modes = Self.modes(.anyEvent)
        let cases: [(MouseEventKind, MouseButton, Int, String)] = [
            (.press, .right, 2, "M"), (.release, .middle, 1, "m"), (.motion, .none, 35, "M"), (
                .wheel,
                .wheelDown,
                65,
                "M"
            ),
        ]
        for (kind, button, code, final) in cases {
            let bytes = MouseEncoder.encode(Self.event(kind, button, modifiers), modes: modes)
            #expect(bytes == Self.sgr("\(code + bits);1;1\(final)"))
        }
    }

    @Test func legacyReports() {
        let modes = Self.modes(.anyEvent, .legacy)
        let encode = { (event: MouseEvent) in MouseEncoder.encode(event, modes: modes) }
        #expect(encode(Self.event(.press, .left)) == Self.legacy(32, 33, 33))
        #expect(encode(Self.event(.press, .right, column: 9, row: 4)) == Self.legacy(34, 42, 37))
        #expect(encode(Self.event(.release, .right, column: 9, row: 4)) == Self.legacy(35, 42, 37))
        #expect(encode(Self.event(.release, .left, [.shift, .control])) == Self.legacy(32 + 3 + 20, 33, 33))
        #expect(encode(Self.event(.motion, .left)) == Self.legacy(64, 33, 33))
        #expect(encode(Self.event(.motion, .none, .meta)) == Self.legacy(32 + 35 + 8, 33, 33))
        #expect(encode(Self.event(.wheel, .wheelUp)) == Self.legacy(96, 33, 33))
        #expect(encode(Self.event(.wheel, .wheelRight, [.shift, .meta, .control])) == Self.legacy(127, 33, 33))
    }

    @Test func legacyStopsPastCoordinate223() {
        let modes = Self.modes(.normal, .legacy)
        for (position, byte) in [(221, UInt8(254)), (222, UInt8(255))] {
            let atColumn = MouseEncoder.encode(Self.event(.press, .left, column: position), modes: modes)
            #expect(atColumn == Self.legacy(32, byte, 33))
            let atRow = MouseEncoder.encode(Self.event(.press, .left, row: position), modes: modes)
            #expect(atRow == Self.legacy(32, 33, byte))
        }
        #expect(MouseEncoder.encode(Self.event(.press, .left, column: 223), modes: modes) == nil)
        #expect(MouseEncoder.encode(Self.event(.press, .left, row: 223), modes: modes) == nil)
        #expect(MouseEncoder.encode(Self.event(.wheel, .wheelUp, column: 500, row: 500), modes: modes) == nil)
        #expect(MouseEncoder.maxLegacyCoordinate == 223)
    }

    @Test func sgrHasNoCoordinateLimit() {
        let bytes = MouseEncoder.encode(Self.event(.press, .left, column: 223, row: 499), modes: Self.modes(.normal))
        #expect(bytes == Self.sgr("0;224;500M"))
    }

    @Test func negativePositionIsNotReported() {
        #expect(MouseEncoder.encode(Self.event(.press, .left, column: -1), modes: Self.modes(.normal)) == nil)
        #expect(MouseEncoder.encode(Self.event(.press, .left, row: -1), modes: Self.modes(.normal)) == nil)
    }
}
