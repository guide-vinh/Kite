import TerminalCore
@testable import TerminalKit
import Testing

/// The engine's host changes (T10): merged over every feed until the host takes them, and a host-only change (title,
/// bell, OSC 7) still wakes the view.
struct TerminalEngineHostChangesTests {
    private static func engine() -> TerminalEngine {
        TerminalEngine(columns: 20, rows: 5)
    }

    @Test func changesFromSeveralFeedsAreMergedUntilTaken() {
        let engine = Self.engine()
        engine.feed(Array("\u{1B}]2;first\u{07}\u{07}".utf8))
        engine.feed(Array("\u{1B}]2;second\u{07}\u{07}".utf8))
        let changes = engine.takeHostChanges()
        #expect(changes.title == "second")
        #expect(!changes.titleCleared)
        #expect(changes.bellCount == 2)
        #expect(engine.title == "second")
        #expect(engine.takeHostChanges() == TerminalHostChanges())
    }

    @Test func aClearAfterATitleInLaterFeedsWins() {
        let engine = Self.engine()
        engine.feed(Array("\u{1B}[22t".utf8)) // saves the empty title
        engine.feed(Array("\u{1B}]2;named\u{07}".utf8))
        engine.feed(Array("\u{1B}[23t".utf8)) // restores it: cleared
        let changes = engine.takeHostChanges()
        #expect(changes.title == nil)
        #expect(changes.titleCleared)
        #expect(engine.title.isEmpty)
    }

    @Test func mergeKeepsTheLastTitleChange() {
        var changes = TerminalHostChanges(titleCleared: true, bellCount: 1)
        changes.merge(TerminalHostChanges(title: "later", workingDirectoryChanged: true, bellCount: 2))
        #expect(changes == TerminalHostChanges(title: "later", workingDirectoryChanged: true, bellCount: 3))
        changes.merge(TerminalHostChanges(titleCleared: true, clipboardWrite: "text"))
        #expect(changes.title == nil)
        #expect(changes.titleCleared)
        #expect(changes.workingDirectoryChanged)
        #expect(changes.clipboardWrite == "text")
    }

    @Test func hostOnlyChangeCallsTheChangeHook() {
        let engine = Self.engine()
        let changes = Counter()
        engine.setOnChange { changes.increment() }
        engine.feed(Array("\u{07}".utf8))
        #expect(changes.value == 1)
        engine.feed(Array("\u{1B}]7;file:///tmp\u{07}".utf8))
        #expect(changes.value == 2)
        #expect(engine.workingDirectory == "/tmp")
        engine.feed(Array("\u{1B}[?5h".utf8)) // DECSCNM alone
        #expect(changes.value == 3)
        #expect(engine.takeFrame().isReverseVideo)
    }
}
