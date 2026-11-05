@testable import TerminalCore
import Testing

/// Round B3 of brief T17: `TerminalPackedStyle` (the 12-byte style of scrollback style runs) and
/// `TerminalCompactStyleRun` (10-byte runs without an underline colour) give back exactly the style they were made
/// from, for every colour kind, underline style and attribute, and two packed styles are equal exactly when their
/// styles are.
struct PackedStyleTests {
    private static let colors: [TerminalColor] = [
        .default, .indexed(0), .indexed(7), .indexed(255),
        .rgb(red: 0, green: 0, blue: 0), .rgb(red: 255, green: 255, blue: 255),
        .rgb(red: 1, green: 2, blue: 3), .rgb(red: 0xAB, green: 0, blue: 0xCD),
    ]
    private static let underlines: [TerminalUnderlineStyle] = [.none, .single, .double, .curly, .dotted, .dashed]
    private static let randomStyleCount = 5000
    private static let seed: UInt64 = 0xB3

    @Test func runsAreFourteenBytes() {
        #expect(MemoryLayout<TerminalPackedStyle>.size == 12)
        #expect(MemoryLayout<TerminalStyleRun>.stride == 14)
    }

    @Test func everyColourKindInEveryRoleRoundTrips() {
        for color in Self.colors {
            for other in Self.colors {
                let styles = [
                    TerminalStyle(foreground: color, background: other, underlineColor: .default),
                    TerminalStyle(foreground: other, background: .default, underlineColor: color),
                    TerminalStyle(foreground: .default, background: color, underlineColor: other),
                ]
                for style in styles {
                    #expect(TerminalPackedStyle(style).style == style)
                    let run = TerminalStyleRun(start: 7, style: style)
                    #expect(TerminalCompactStyleRun.fits(run) == (style.underlineColor == .default))
                    if TerminalCompactStyleRun.fits(run) {
                        #expect(TerminalCompactStyleRun(run).run == run)
                    }
                }
            }
        }
    }

    @Test func everyUnderlineAndAttributeRoundTrips() {
        for underline in Self.underlines {
            for bits in 0 ... Int(UInt8.max) {
                let style = TerminalStyle(
                    underlineColor: .indexed(4),
                    underline: underline,
                    attributes: TerminalStyleAttributes(rawValue: UInt8(bits))
                )
                #expect(TerminalPackedStyle(style).style == style)
                let plain = TerminalStyle(underline: underline, attributes: style.attributes)
                #expect(TerminalCompactStyleRun(TerminalStyleRun(start: 1, style: plain)).run.style == plain)
            }
        }
    }

    @Test func randomStylesRoundTripAndCompareLikeTheirStyles() {
        var random = SplitMix64(seed: Self.seed)
        let styles = (0 ..< Self.randomStyleCount).map { _ in Self.randomStyle(&random) }
        for (index, style) in styles.enumerated() {
            let packed = TerminalPackedStyle(style)
            #expect(packed.style == style)
            let other = styles[(index + 1) % styles.count]
            #expect((packed == TerminalPackedStyle(other)) == (style == other))
            var run = TerminalStyleRun(start: UInt16(index % TerminalLimits.maxColumns), style: style)
            #expect(run.style == style)
            #expect(run.hasDefaultUnderlineColor == (style.underlineColor == .default))
            if TerminalCompactStyleRun.fits(run) {
                #expect(TerminalCompactStyleRun(run).run == run)
            }
            run.style = other
            #expect(run.style == other && run.start == UInt16(index % TerminalLimits.maxColumns))
        }
    }

    private static func randomStyle(_ random: inout SplitMix64) -> TerminalStyle {
        TerminalStyle(
            foreground: randomColor(&random),
            background: randomColor(&random),
            underlineColor: randomColor(&random),
            underline: underlines[Int(random.next() % UInt64(underlines.count))],
            attributes: TerminalStyleAttributes(rawValue: UInt8(truncatingIfNeeded: random.next()))
        )
    }

    private static func randomColor(_ random: inout SplitMix64) -> TerminalColor {
        let value = random.next()
        switch value % 3 {
        case 0:
            return .default
        case 1:
            return .indexed(UInt8(truncatingIfNeeded: value >> 8))
        default:
            return .rgb(
                red: UInt8(truncatingIfNeeded: value >> 8),
                green: UInt8(truncatingIfNeeded: value >> 16),
                blue: UInt8(truncatingIfNeeded: value >> 24)
            )
        }
    }
}
