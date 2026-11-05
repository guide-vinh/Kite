import TerminalCore
import Testing

/// Random mouse events (brief T11 A4): every legacy report is `ESC [ M` and three bytes ≥ 32; every SGR report parses
/// back to the event's code, coordinates and final byte.
struct MouseEncoderFuzzTests {
    private static let iterations = 10000
    private static let seed: UInt64 = 0x7E11A4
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

    @Test func reportsAreWellFormed() throws {
        var random = SplitMix64(seed: Self.seed)
        var counts = (legacy: 0, sgr: 0)
        for _ in 0 ..< Self.iterations {
            var modes = TerminalModes()
            modes.mouseTracking = try #require(Self.trackings.randomElement(using: &random))
            modes.mouseEncoding = Bool.random(using: &random) ? .sgr : .legacy
            let event = try MouseEvent(
                kind: #require(Self.kinds.randomElement(using: &random)),
                button: #require(MouseButton.allCases.randomElement(using: &random)),
                column: Int.random(in: 0 ... Self.maxCoordinate, using: &random),
                row: Int.random(in: 0 ... Self.maxCoordinate, using: &random),
                modifiers: #require(Self.modifierSets.randomElement(using: &random))
            )
            guard let bytes = MouseEncoder.encode(event, modes: modes) else {
                continue
            }
            #expect(modes.mouseTracking != .off)
            if modes.mouseEncoding == .legacy {
                counts.legacy += 1
                #expect(bytes.count == 6)
                #expect(Array(bytes.prefix(3)) == [0x1B, 0x5B, 0x4D])
                #expect(bytes.dropFirst(3).allSatisfy { $0 >= 32 })
                #expect(Int(bytes[4]) - 32 == event.column + 1)
                #expect(Int(bytes[5]) - 32 == event.row + 1)
            } else {
                counts.sgr += 1
                let parsed = try #require(Self.parseSGR(bytes))
                #expect(parsed.column == event.column + 1)
                #expect(parsed.row == event.row + 1)
                #expect(parsed.isRelease == (event.kind == .release))
                #expect((parsed.code & 32 != 0) == (event.kind == .motion))
                #expect((parsed.code & 4 != 0) == event.modifiers.contains(.shift))
                #expect((parsed.code & 8 != 0) == event.modifiers.contains(.meta))
                #expect((parsed.code & 16 != 0) == event.modifiers.contains(.control))
                #expect((parsed.code & 64 != 0) == event.button.isWheel)
            }
        }
        #expect(counts.legacy > 500)
        #expect(counts.sgr > 500)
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
