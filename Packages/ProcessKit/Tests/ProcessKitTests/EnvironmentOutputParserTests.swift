import Foundation
@testable import ProcessKit
import Testing

struct EnvironmentOutputParserTests {
    private static let marker = "__TEST_MARKER__"
    private let parser = EnvironmentOutputParser(marker: marker)

    private func output(_ text: String) -> Data {
        Data(text.utf8)
    }

    @Test func ignoresNoiseBeforeMarker() throws {
        let variables = try parser.parse(output("rc noise\nA=fake\0\(Self.marker)A=1\0B=2\0"))
        #expect(variables == ["A": "1", "B": "2"])
    }

    @Test func usesFirstMarkerOccurrence() throws {
        let variables = try parser.parse(output("\(Self.marker)X=\(Self.marker)\0"))
        #expect(variables == ["X": Self.marker])
    }

    @Test func missingMarkerThrows() {
        #expect(throws: EnvironmentOutputParser.Failure.markerMissing) {
            try parser.parse(output("A=1\0B=2\0"))
        }
    }

    @Test func emptyOutputThrowsMarkerMissing() {
        #expect(throws: EnvironmentOutputParser.Failure.markerMissing) {
            try parser.parse(Data())
        }
    }

    @Test func markerWithNothingAfterThrowsNoEntries() {
        #expect(throws: EnvironmentOutputParser.Failure.noEntries) {
            try parser.parse(output("noise\(Self.marker)"))
        }
    }

    @Test func markerWithOnlyInvalidEntriesThrowsNoEntries() {
        #expect(throws: EnvironmentOutputParser.Failure.noEntries) {
            try parser.parse(output("\(Self.marker)NOEQUALS\0=value\0"))
        }
    }

    @Test func valueMayContainEquals() throws {
        let variables = try parser.parse(output("\(Self.marker)OPTS=a=b=c\0EMPTY=\0"))
        #expect(variables == ["OPTS": "a=b=c", "EMPTY": ""])
    }

    @Test func valueMayContainNewline() throws {
        let variables = try parser.parse(output("\(Self.marker)MULTI=line1\nline2\nNOT=AN_ENTRY\0"))
        #expect(variables == ["MULTI": "line1\nline2\nNOT=AN_ENTRY"])
    }

    @Test func unicodeNameAndValue() throws {
        let variables = try parser.parse(output("\(Self.marker)TÊN_BIẾN=giá trị ✓ 🪁\0"))
        #expect(variables == ["TÊN_BIẾN": "giá trị ✓ 🪁"])
    }

    @Test func trailingNulTerminatesLastEntry() throws {
        let variables = try parser.parse(output("\(Self.marker)LAST=value\0"))
        #expect(variables == ["LAST": "value"])
    }

    @Test func trailingUnterminatedFragmentIsDropped() throws {
        let variables = try parser.parse(output("\(Self.marker)A=1\0logout noise B=2"))
        #expect(variables == ["A": "1"])
    }

    @Test func entryWithoutEqualsOrNameIsSkipped() throws {
        let variables = try parser.parse(output("\(Self.marker)GARBAGE\0=nameless\0\0OK=yes\0"))
        #expect(variables == ["OK": "yes"])
    }

    @Test func invalidUTF8EntryIsSkipped() throws {
        var data = output("\(Self.marker)")
        data.append(contentsOf: [0x42, 0x3D, 0xFF, 0xFE, 0x00])
        data.append(output("GOOD=1\0"))
        #expect(try parser.parse(data) == ["GOOD": "1"])
    }

    @Test func duplicateNameLastWins() throws {
        let variables = try parser.parse(output("\(Self.marker)A=first\0A=second\0"))
        #expect(variables == ["A": "second"])
    }
}
