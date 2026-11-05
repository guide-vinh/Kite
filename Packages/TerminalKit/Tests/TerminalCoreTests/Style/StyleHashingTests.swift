@testable import TerminalCore
import Testing

/// Round B1 of brief T17: `TerminalStyle.hash(into:)` packs the fields into two words. Equal styles must hash
/// equally, and styles that differ in any one field must not collide (the packing keeps every field apart).
struct StyleHashingTests {
    private static let colours: [TerminalColor] = [
        .default, .indexed(0), .indexed(1), .indexed(255), .rgb(red: 0, green: 0, blue: 0),
        .rgb(red: 0, green: 0, blue: 1), .rgb(red: 1, green: 0, blue: 0), .rgb(red: 0, green: 1, blue: 0),
        .rgb(red: 255, green: 255, blue: 255),
    ]

    /// One style per value of each field, the other fields at their defaults, plus a few combinations.
    private static var styles: [TerminalStyle] {
        var styles = colours.map { TerminalStyle(foreground: $0) }
        styles += colours.dropFirst().map { TerminalStyle(background: $0) }
        styles += colours.dropFirst().map { TerminalStyle(underlineColor: $0) }
        styles += [TerminalUnderlineStyle.single, .double, .curly, .dotted, .dashed]
            .map { TerminalStyle(underline: $0) }
        styles += (0 ..< 8).map { TerminalStyle(attributes: TerminalStyleAttributes(rawValue: 1 << $0)) }
        styles.append(TerminalStyle(foreground: .indexed(1), background: .indexed(1), attributes: .bold))
        styles.append(TerminalStyle(foreground: .indexed(1), background: .indexed(2), attributes: .bold))
        return styles
    }

    @Test func equalStylesHashEqually() {
        for style in Self.styles {
            let copy = TerminalStyle(
                foreground: style.foreground,
                background: style.background,
                underlineColor: style.underlineColor,
                underline: style.underline,
                attributes: style.attributes
            )
            #expect(copy.hashValue == style.hashValue)
        }
    }

    @Test func differentStylesDoNotCollide() {
        let styles = Self.styles
        #expect(Set(styles).count == styles.count)
        #expect(Set(styles.map(\.hashValue)).count == styles.count)
    }
}
