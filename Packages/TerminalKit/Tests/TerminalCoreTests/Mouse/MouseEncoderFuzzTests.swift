import TerminalCore
import Testing

/// Random mouse events (brief T11 A4): every legacy report is `ESC [ M` and three bytes ≥ 32; every SGR report parses
/// back to the event's code, coordinates and final byte. Event `i` uses `FuzzConfiguration.seed(base: seed, index: i)`
/// (brief T18), so the long run (`LongFuzzTests`) and a replay draw the same event as this test.
struct MouseEncoderFuzzTests {
    private static let iterations = 10000
    /// Each encoding must be produced at least this often in `iterations` events.
    private static let minimumPerEncoding = 500
    static let seed: UInt64 = 0x7E11A4
    private static let maxCoordinate = 260
    private static let trackings: [MouseTrackingMode] = [.off, .normal, .buttonEvent, .anyEvent]
    private static let kinds: [MouseEventKind] = [.press, .release, .motion, .wheel]
    private static let modifierSets: [MouseModifiers] = [
        [],
        .shift,
        .meta,
        .control,
        [.shift, .control],
        [.shift, .meta, .control],
    ]

    /// What one fuzz event gave: the encoding it was reported in (`nil` when nothing was sent) and its violation.
    struct Outcome {
        var encoding: MouseReportEncoding?
        var violation: String?
    }

    @Test func reportsAreWellFormed() {
        var counts = (legacy: 0, sgr: 0)
        for index in 0 ..< Self.iterations {
            let outcome = Self.check(index: index)
            #expect(outcome.violation == nil, "\(outcome.violation ?? "")")
            switch outcome.encoding {
            case .legacy: counts.legacy += 1
            case .sgr: counts.sgr += 1
            case nil: continue
            }
        }
        #expect(counts.legacy > Self.minimumPerEncoding)
        #expect(counts.sgr > Self.minimumPerEncoding)
    }

    /// Event `index`: its first violation, or `nil`.
    static func violation(index: Int) -> String? {
        check(index: index).violation
    }

    /// Encodes event `index` and checks its report.
    static func check(index: Int) -> Outcome {
        let seed = FuzzConfiguration.seed(base: seed, index: index)
        var random = SplitMix64(seed: seed)
        var modes = TerminalModes()
        modes.mouseTracking = pick(trackings, &random)
        modes.mouseEncoding = random.next() % 2 == 0 ? .sgr : .legacy
        let event = MouseEvent(
            kind: pick(kinds, &random),
            button: pick(MouseButton.allCases, &random),
            column: Int(random.next() % UInt64(maxCoordinate + 1)),
            row: Int(random.next() % UInt64(maxCoordinate + 1)),
            modifiers: pick(modifierSets, &random)
        )
        guard let bytes = MouseEncoder.encode(event, modes: modes) else {
            return Outcome()
        }
        let violation = modes.mouseTracking == .off ? "a report while tracking is off"
            : modes.mouseEncoding == .legacy ? legacyViolation(bytes, event) : sgrViolation(bytes, event)
        return Outcome(encoding: modes.mouseEncoding, violation: violation.map { "seed \(seed) index \(index): \($0)" })
    }

    private static func legacyViolation(_ bytes: [UInt8], _ event: MouseEvent) -> String? {
        guard bytes.count == 6, Array(bytes.prefix(3)) == [0x1B, 0x5B, 0x4D],
              bytes.dropFirst(3).allSatisfy({ $0 >= 32 })
        else {
            return "legacy report \(bytes) is not ESC [ M and three bytes >= 32"
        }
        guard Int(bytes[4]) - 32 == event.column + 1, Int(bytes[5]) - 32 == event.row + 1 else {
            return "legacy report \(bytes) has the wrong coordinates"
        }
        return nil
    }

    private static func sgrViolation(_ bytes: [UInt8], _ event: MouseEvent) -> String? {
        guard let parsed = parseSGR(bytes) else {
            return "SGR report \(bytes) does not parse"
        }
        let isRight = parsed.column == event.column + 1 && parsed.row == event.row + 1
            && parsed.isRelease == (event.kind == .release)
            && (parsed.code & 32 != 0) == (event.kind == .motion)
            && (parsed.code & 4 != 0) == event.modifiers.contains(.shift)
            && (parsed.code & 8 != 0) == event.modifiers.contains(.meta)
            && (parsed.code & 16 != 0) == event.modifiers.contains(.control)
            && (parsed.code & 64 != 0) == event.button.isWheel
        return isRight ? nil : "SGR report \(bytes) does not match the event"
    }

    private static func pick<Element>(_ elements: [Element], _ random: inout SplitMix64) -> Element {
        elements[Int(random.next() % UInt64(elements.count))]
    }

    /// `ESC [ < code ; x ; y M|m` → its numbers and whether the final is `m`.
    private static func parseSGR(_ bytes: [UInt8]) -> (code: Int, column: Int, row: Int, isRelease: Bool)? {
        guard bytes.count > 4, Array(bytes.prefix(3)) == [0x1B, 0x5B, 0x3C], let final = bytes.last,
              final == UInt8(ascii: "M") || final == UInt8(ascii: "m")
        else {
            return nil
        }
        let body = String(decoding: bytes.dropFirst(3).dropLast(), as: UTF8.self)
        let numbers = body.split(separator: ";").compactMap { Int($0) }
        guard numbers.count == 3 else {
            return nil
        }
        return (numbers[0], numbers[1], numbers[2], final == UInt8(ascii: "m"))
    }
}
