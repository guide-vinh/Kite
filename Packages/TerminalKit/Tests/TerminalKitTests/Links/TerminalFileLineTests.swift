@testable import TerminalKit
import Testing

/// The line target of a `file://` link's URI fragment (brief T12w B2): `L12`, `12`, `L12:3`, `12:3`, `L12C3`, `L`/`C`
/// in any case, positive integers only; anything else is no line.
struct TerminalFileLineTests {
    @Test(arguments: [
        ("L12", TerminalFileLine(line: 12)),
        ("l12", TerminalFileLine(line: 12)),
        ("12", TerminalFileLine(line: 12)),
        ("L12:3", TerminalFileLine(line: 12, column: 3)),
        ("12:3", TerminalFileLine(line: 12, column: 3)),
        ("L12C3", TerminalFileLine(line: 12, column: 3)),
        ("l12c3", TerminalFileLine(line: 12, column: 3)),
        ("L1", TerminalFileLine(line: 1)),
    ])
    func acceptedFormats(fragment: String, expected: TerminalFileLine) {
        #expect(TerminalFileLine.fileLine(fromFragment: fragment) == expected)
    }

    @Test(arguments: [
        "", "L", "L0", "0", "L-1", "-1", "+5", "L+5", "L12:", "L12:0", "12C3", "L12C", "L12:3:4", "L12-L20",
        "L12 ", " L12", "intro", "L1x", "12:3x", "L١٢", "L99999999999999999999999", "L12:99999999999999999999999",
        "LL12", "C12",
    ])
    func rejectedFragments(fragment: String) {
        #expect(TerminalFileLine.fileLine(fromFragment: fragment) == nil)
    }

    @Test func noFragmentIsNoLine() {
        #expect(TerminalFileLine.fileLine(fromFragment: nil) == nil)
    }

    @Test func columnDefaultsToNil() {
        #expect(TerminalFileLine(line: 4).column == nil)
    }
}
