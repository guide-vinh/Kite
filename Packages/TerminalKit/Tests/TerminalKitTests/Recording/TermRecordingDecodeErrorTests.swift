import Testing

@Suite("TermRecording decode errors")
struct TermRecordingDecodeErrorTests {
    /// A valid header; events start on line 7.
    private static let header = [
        "KITE-TERMREC 1", "program vim", "version 9.1", "size 24x80", "recorded 2026-11-05", "events",
    ]

    private static func text(_ lines: [String]) -> String {
        lines.joined(separator: "\n") + "\n"
    }

    private static func withEvents(_ events: [String]) -> String {
        text(header + events + ["end"])
    }

    static let cases: [DecodeErrorCase] = [
        DecodeErrorCase(
            name: "bad magic",
            text: text(["KITE-TERM 1"] + header.dropFirst() + ["end"]),
            error: .badMagic
        ),
        DecodeErrorCase(name: "empty text", text: "", error: .badMagic),
        DecodeErrorCase(
            name: "unsupported version",
            text: text(["KITE-TERMREC 3"] + header.dropFirst() + ["end"]),
            error: .unsupportedVersion("3")
        ),
        DecodeErrorCase(
            name: "missing header line",
            text: text(header.filter { !$0.hasPrefix("version") } + ["end"]),
            error: .missingHeaderLine(expected: "version", line: 3)
        ),
        DecodeErrorCase(
            name: "out-of-order header",
            text: text([header[0], header[2], header[1]] + header.dropFirst(3) + ["end"]),
            error: .missingHeaderLine(expected: "program", line: 2)
        ),
        DecodeErrorCase(
            name: "missing events line",
            text: text(Array(header.dropLast()) + ["end"]),
            error: .missingHeaderLine(expected: "events", line: 6)
        ),
        DecodeErrorCase(
            name: "zero size",
            text: text(header.map { $0.hasPrefix("size") ? "size 0x80" : $0 } + ["end"]),
            error: .badSize(line: 4)
        ),
        DecodeErrorCase(
            name: "non-numeric size",
            text: text(header.map { $0.hasPrefix("size") ? "size tallxwide" : $0 } + ["end"]),
            error: .badSize(line: 4)
        ),
        DecodeErrorCase(
            name: "bad date",
            text: text(header.map { $0.hasPrefix("recorded") ? "recorded 2026-11-05T10:00Z" : $0 } + ["end"]),
            error: .badDate(line: 5)
        ),
        DecodeErrorCase(name: "bad resize size", text: withEvents(["r 5 30x0"]), error: .badSize(line: 7)),
        DecodeErrorCase(
            name: "bad base64",
            text: withEvents(["o 0 aGk=", "o 1 not*base64"]),
            error: .badBase64(line: 8)
        ),
        DecodeErrorCase(name: "empty output", text: withEvents(["o 0 "]), error: .emptyOutput(line: 7)),
        DecodeErrorCase(
            name: "decreasing time",
            text: withEvents(["o 10 aGk=", "r 9 30x100"]),
            error: .decreasingTime(line: 8)
        ),
        DecodeErrorCase(name: "unknown event kind", text: withEvents(["x 0 aGk="]), error: .unknownEventKind(line: 7)),
        DecodeErrorCase(
            name: "input event in version 1",
            text: withEvents(["o 0 aGk=", "i 1 aGk="]),
            error: .inputInVersion1(line: 8)
        ),
        DecodeErrorCase(name: "missing payload", text: withEvents(["o 0"]), error: .malformedEvent(line: 7)),
        DecodeErrorCase(name: "negative time", text: withEvents(["o -1 aGk="]), error: .malformedEvent(line: 7)),
        DecodeErrorCase(name: "non-numeric time", text: withEvents(["o soon aGk="]), error: .malformedEvent(line: 7)),
        DecodeErrorCase(name: "missing end", text: text(header + ["o 0 aGk="]), error: .missingEnd),
        DecodeErrorCase(
            name: "trailing content",
            text: text(header + ["end", "o 0 aGk="]),
            error: .trailingContent(line: 8)
        ),
        DecodeErrorCase(
            name: "trailing empty line",
            text: text(header + ["end", ""]),
            error: .trailingContent(line: 8)
        ),
    ]

    @Test(arguments: cases)
    func decodingFails(_ testCase: DecodeErrorCase) {
        #expect(throws: testCase.error) {
            try TermRecordingDecoder.decode(testCase.text)
        }
    }

    @Test func validTextWithAndWithoutFinalLineBreakDecodes() throws {
        let events = ["o 0 aGk=", "r 0 30x100", "o 0 aGk="]
        let withBreak = try TermRecordingDecoder.decode(Self.withEvents(events))
        let withoutBreak = try TermRecordingDecoder.decode(String(Self.withEvents(events).dropLast()))
        #expect(withBreak == withoutBreak)
        #expect(withBreak.events.count == 3)
    }
}
