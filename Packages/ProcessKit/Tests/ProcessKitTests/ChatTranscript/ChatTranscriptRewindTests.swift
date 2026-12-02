import CoreKit
@testable import ProcessKit
import Testing

/// Rewinds: a new line branching off an earlier line removes the abandoned branch (invented fork).
struct ChatTranscriptRewindTests {
    private typealias L = ChatLines

    private static let firstBranch = [
        L.user("u1", parent: nil, content: "Start"),
        L.assistant("a1", parent: "u1", message: "m1", block: L.text("Answer one")),
        L.user("u2", parent: "a1", content: "Try approach A"),
        L.assistant(
            "a2",
            parent: "u2",
            message: "m2",
            block: L.toolUse("toolu_a", name: "Bash", input: ["command": "a"])
        ),
        L.user("u3", parent: "a2", content: [L.toolResult("toolu_a", content: "done")]),
        L.system("s1", parent: "u3", subtype: "turn_duration", extra: ["durationMs": 10]),
        L.assistant("a3", parent: "s1", message: "m3", block: L.text("A is done")),
    ]

    @Test func aRewindRemovesTheAbandonedBranch() {
        var builder = ChatTranscriptBuilder()
        _ = builder.append(L.lines(Self.firstBranch))
        let delta = builder.append(L.lines([
            L.user("u4", parent: "a1", content: "Try approach B instead"),
            L.assistant("a4", parent: "u4", message: "m4", block: L.text("B it is")),
        ]))
        #expect(Set(delta.removed) == ["user:u2", "tool:toolu_a", "note:s1", "text:a3:0"])
        #expect(delta.inserted.map(\.id) == ["user:u4", "text:a4:0"])
        #expect(builder.items.map(\.id) == ["user:u1", "text:a1:0", "user:u4", "text:a4:0"])
    }

    @Test func aRewindInsideOneBatchNeverShowsTheBranch() {
        var builder = ChatTranscriptBuilder()
        let delta = builder.append(L.lines(Self.firstBranch + [L.user("u4", parent: "a1", content: "B")]))
        #expect(delta.removed.isEmpty, "never sent, so nothing to remove")
        #expect(delta.inserted.map(\.id) == ["user:u1", "text:a1:0", "user:u4"])
    }

    @Test func aParentThatIsASideRecordIsNotARewind() {
        var builder = ChatTranscriptBuilder()
        _ = builder.append(L.lines([
            L.user("u1", parent: nil, content: "Start"),
            L.assistant("a1", parent: "u1", message: "m1", block: L.text("Answer")),
            L.system("s1", parent: "a1", subtype: "turn_duration", extra: ["durationMs": 5]),
        ]))
        let delta = builder.append(L.lines([
            L.user("u2", parent: "s1", content: "Next"),
            L.user("u3", parent: "u2", content: "And one more"),
        ]))
        #expect(delta.removed.isEmpty)
        #expect(builder.items.count == 5)
    }

    @Test func anUnknownParentIsNotARewind() {
        var builder = ChatTranscriptBuilder()
        _ = builder.append(L.lines([L.user("u1", parent: nil, content: "Start")]))
        let delta = builder.append(L.lines([L.user("u2", parent: "skipped-attachment", content: "Next")]))
        #expect(delta.removed.isEmpty)
        #expect(builder.items.count == 2)
    }
}
