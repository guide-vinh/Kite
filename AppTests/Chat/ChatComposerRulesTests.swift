import AppKit
import CoreKit
import Foundation
@testable import Kite
import Testing

/// CHATSEND: when the composer sends, shows Stop and the waiting notice (`ChatComposerRules`), the activity from the
/// Chat's state and the facts' status, and its keys (`ChatComposerKeyAction`). Pure.
struct ChatComposerRulesTests {
    private typealias Activity = ChatComposerRules.Activity

    @Test func theActivityComesFromTheStateAndTheFactsStatus() {
        #expect(Activity(state: .closed, status: .working) == .noSession)
        #expect(Activity(state: .notAgentTab, status: nil) == .noSession)
        #expect(Activity(state: .showing, status: nil) == .idle)
        #expect(Activity(state: .showing, status: .idle) == .idle)
        #expect(Activity(state: .showing, status: .failed) == .idle)
        #expect(Activity(state: .showing, status: .working) == .working)
        #expect(Activity(state: .notFound(foldersSearched: []), status: nil) == .idle, "Claude runs; no files found")
        for reason in [AgentWaitReason.permission, .input, .dialog, .other] {
            #expect(Activity(state: .showing, status: .waiting(reason)) == .waitingForChoice)
        }
    }

    @Test func sendsOnlyTextToASessionThatCanTakeIt() {
        #expect(ChatComposerRules(draft: "hello", activity: .idle).canSend)
        #expect(ChatComposerRules(draft: "hello", activity: .working).canSend, "Claude Code queues typed input")
        #expect(!ChatComposerRules(draft: "hello", activity: .waitingForChoice).canSend, "text would land in a menu")
        #expect(!ChatComposerRules(draft: "hello", activity: .noSession).canSend)
        #expect(!ChatComposerRules(draft: " \n\t ", activity: .idle).canSend, "blank")
        #expect(!ChatComposerRules(draft: "", activity: .idle).canSend)
        #expect(!ChatComposerRules(draft: "hello", activity: .idle, isSubmitting: true).canSend, "one send at a time")
    }

    @Test func theMessageIsTheDraftWithoutOuterBlanks() {
        #expect(ChatComposerRules(draft: "\n  two\nlines  \n\n", activity: .idle).message == "two\nlines")
        #expect(ChatComposerRules(draft: "   ", activity: .idle).message == nil)
    }

    @Test func stopWhileWorkingAndTheNoticeWhileWaiting() {
        let working = ChatComposerRules(draft: "", activity: .working)
        #expect(working.showsStop && !working.showsWaitingNotice)
        let waiting = ChatComposerRules(draft: "", activity: .waitingForChoice)
        #expect(!waiting.showsStop && waiting.showsWaitingNotice)
        for activity in [Activity.idle, .noSession] {
            let rules = ChatComposerRules(draft: "x", activity: activity)
            #expect(!rules.showsStop && !rules.showsWaitingNotice)
        }
    }

    @Test func returnSendsShiftReturnAddsALineCommandPeriodStops() {
        let action = { (key: Character?, flags: NSEvent.ModifierFlags) in
            ChatComposerKeyAction.action(key: key, flags: flags, hasMarkedText: false)
        }
        #expect(action("\r", []) == .send)
        #expect(action("\r", [.command]) == .send)
        #expect(action(ChatComposerKeyAction.keypadEnter, []) == .send)
        #expect(action("\r", [.shift]) == .newline)
        #expect(action("\r", [.option]) == .newline)
        #expect(action("\r", [.capsLock, .numericPad]) == .send, "ignored flags")
        #expect(action("\r", [.control]) == .passThrough)
        #expect(action(".", [.command]) == .stop)
        #expect(action("\u{1B}", []) == .ignore, "Esc never interrupts the agent")
        #expect(action("a", []) == .passThrough)
        #expect(action(nil, []) == .passThrough)
    }

    @Test func anInputMethodCompositionOwnsEveryKey() {
        let keys: [(Character, NSEvent.ModifierFlags)] = [("\r", []), ("\u{1B}", []), (".", [.command])]
        for (key, flags) in keys {
            #expect(ChatComposerKeyAction.action(key: key, flags: flags, hasMarkedText: true) == .passThrough)
        }
    }
}
