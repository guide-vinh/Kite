import CoreKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Step 50 A3: the one parser both engines use for OSC 9 and OSC 777 payloads.
struct TerminalAgentSignalParserTests {
    private static func parse(_ number: Int, _ text: String) -> TerminalAgentSignal? {
        TerminalAgentSignalParser.parse(number: number, payload: Array(text.utf8)[...])
    }

    private static func message(_ body: String, title: String? = nil) -> TerminalAgentSignal {
        .attention(TerminalAgentMessage(title: title, body: body))
    }

    @Test(arguments: [
        ("4;0", TerminalAgentProgress.remove),
        ("4;0;55", .remove),
        ("4;1;50", .set(percent: 50)),
        ("4;1", .set(percent: nil)),
        ("4;1;", .set(percent: nil)),
        ("4;1;250", .set(percent: 100)),
        ("4;1;0000099999", .set(percent: 100)),
        ("4;2", .error(percent: nil)),
        ("4;2;30", .error(percent: 30)),
        ("4;3", .indeterminate),
        ("4;3;70", .indeterminate),
        ("4;4;10", .warning(percent: 10)),
        ("4;1;20;extra", .set(percent: 20)),
    ])
    func eachProgressState(payload: String, expected: TerminalAgentProgress) {
        #expect(Self.parse(9, payload) == .progress(expected))
    }

    @Test(arguments: ["4", "4;", "4;5", "4;9;1", "4;11", "4;x", "4;1;-5", "4;1;abc", "4;1;5%", "4; 1"])
    func badProgressIsIgnored(payload: String) {
        #expect(Self.parse(9, payload) == nil)
    }

    @Test func plainOSC9IsANotificationAnd94IsNot() {
        #expect(Self.parse(9, "Claude needs your permission") == Self.message("Claude needs your permission"))
        #expect(Self.parse(9, "42 tests passed") == Self.message("42 tests passed"))
        #expect(Self.parse(9, "4 files changed") == Self.message("4 files changed"))
        #expect(Self.parse(9, "") == Self.message(""))
    }

    @Test(arguments: ["9;/Users/sample/project", "1;500", "2;\"Hi\"", "12", "3;tab"])
    func conEmuSubcommandsAreNoNotification(payload: String) {
        #expect(Self.parse(9, payload) == nil)
    }

    @Test func osc777KeepsTheSemicolonsOfItsBody() {
        #expect(Self.parse(777, "notify;Lantern;Done; 3 files; ok") == Self.message(
            "Done; 3 files; ok",
            title: "Lantern"
        ))
        #expect(Self.parse(777, "notify;;body") == Self.message("body"))
        #expect(Self.parse(777, "notify;Only title") == Self.message("", title: "Only title"))
        #expect(Self.parse(777, "notify") == Self.message(""))
    }

    @Test(arguments: ["preexec;x", "Notify;a;b", "notifyx;a;b", ""])
    func other777SubcommandsAreIgnored(payload: String) {
        #expect(Self.parse(777, payload) == nil)
    }

    @Test func otherNumbersAreIgnored() {
        #expect(Self.parse(99, "hello") == nil)
        #expect(Self.parse(633, "A") == nil)
    }

    @Test func textIsSanitized() {
        let hostile = "Run\u{1B}[31m\u{07}\u{202E}gnp.exe\u{0}  now\n\tplease"
        #expect(Self.parse(9, hostile) == Self.message("Run[31mgnp.exe now please"))
        #expect(Self.parse(777, "notify;\u{200F}Ti\u{9B}tle;b\u{7F}ody") == Self.message("body", title: "Title"))
    }

    @Test func textIsCappedLikeATitle() {
        let long = String(repeating: "é", count: TerminalLimits.maxTitleLength * 3)
        guard case let .attention(message)? = Self.parse(9, long) else {
            Issue.record("no notification")
            return
        }
        #expect(message.body.count == TerminalLimits.maxTitleLength)
    }

    @Test func aHugePayloadIsReadOnlyUpToTheOSCCap() {
        let huge = Array(repeating: UInt8(ascii: "a"), count: TerminalLimits.maxOSCPayloadBytes * 8)
        let signal = TerminalAgentSignalParser.parse(number: 9, payload: huge[...])
        #expect(signal == Self.message(String(repeating: "a", count: TerminalLimits.maxTitleLength)))
    }

    @Test func invalidUTF8BecomesReplacementCharacters() {
        let bytes: [UInt8] = Array("ok ".utf8) + [0xFF, 0xFE]
        #expect(TerminalAgentSignalParser.parse(number: 9, payload: bytes[...]) == Self.message("ok \u{FFFD}\u{FFFD}"))
    }
}
