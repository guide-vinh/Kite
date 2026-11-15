import Foundation
@testable import Kite
import Observation
import Testing

/// UX1-02: the focus owner kept per workspace across an in-window project switch, and where the keyboard goes back.
@MainActor
struct WorkspaceFocusOwnerTests {
    /// Stand-in for the views' focus reports.
    @MainActor
    @Observable
    final class Reports {
        var commitField = false
        var editor = false
        var toolWindow: ToolWindow?

        var owner: WorkspaceFocusOwner? {
            WorkspaceFocusOwner.current(commitField: commitField, editor: editor, toolWindow: toolWindow)
        }
    }

    private func memory(over reports: Reports) -> WorkspaceFocusMemory {
        let memory = WorkspaceFocusMemory()
        memory.current = { reports.owner }
        return memory
    }

    @Test func theCommitFieldComesFirstThenTheEditorThenAToolWindow() {
        #expect(WorkspaceFocusOwner.current(commitField: true, editor: true, toolWindow: .changes) == .commitField)
        #expect(WorkspaceFocusOwner.current(commitField: false, editor: true, toolWindow: .terminal) == .editor)
        #expect(WorkspaceFocusOwner
            .current(commitField: false, editor: false, toolWindow: .files) == .toolWindow(.files))
        #expect(WorkspaceFocusOwner.current(commitField: false, editor: false, toolWindow: nil) == nil)
    }

    @Test func eachShownOwnerIsRestoredAndAGoneOneFallsBack() {
        let all: (ToolWindow) -> Bool = { _ in true }
        let none: (ToolWindow) -> Bool = { _ in false }
        let restore = WorkspaceFocusOwner.restore(for:hasEditorTab:isVisible:)
        #expect(restore(nil, true, all) == .fallback, "nothing had the keyboard")
        #expect(restore(.toolWindow(.terminal), true, all) == .toolWindow(.terminal))
        #expect(restore(.toolWindow(.terminal), true, none) == .fallback)
        #expect(restore(.editor, true, none) == .editor)
        #expect(restore(.editor, false, all) == .fallback, "its tab closed")
        #expect(restore(.toolWindow(.files), false, all) == .toolWindow(.files))
        #expect(restore(.toolWindow(.changes), true, none) == .fallback, "its tool window hidden")
        #expect(restore(.commitField, true, all) == .commitField)
        #expect(restore(.commitField, true, none) == .fallback)
        #expect(!WorkspaceFocusOwner.Restore.toolWindow(.terminal).blocksTerminalSelfFocus)
        #expect(WorkspaceFocusOwner.Restore.toolWindow(.files).blocksTerminalSelfFocus)
        #expect(WorkspaceFocusOwner.Restore.editor.blocksTerminalSelfFocus)
        #expect(WorkspaceFocusOwner.Restore.fallback.blocksTerminalSelfFocus)
    }

    @Test func gainsAreRecordedAndLossesAreNot() async {
        let reports = Reports()
        let memory = memory(over: reports)
        reports.editor = true
        #expect(await Poll.until { memory.owner == .editor })
        reports.editor = false // The editor's view torn down by the switch.
        try? await Task.sleep(for: Poll.interval) // Room for the change to be read; nothing to throw here.
        #expect(memory.owner == .editor)
        reports.toolWindow = .files
        #expect(await Poll.until { memory.owner == .toolWindow(.files) })
    }

    @Test func hidingFreezesTheOwnerAndShowingReturnsIt() async {
        let reports = Reports()
        let memory = memory(over: reports)
        reports.editor = true // Not delivered yet: `hide()` reads it.
        #expect(memory.hide(), "the editor has the keyboard: the window takes it away")
        #expect(memory.owner == .editor)
        #expect(memory.blocksTerminalSelfFocus, "hidden: its terminal never takes the keyboard")
        reports.editor = false
        reports.toolWindow = .terminal // A focus report while hidden is not recorded.
        try? await Task.sleep(for: Poll.interval) // Room for the change to be read; nothing to throw here.
        #expect(memory.owner == .editor)
        let shown = memory.show()
        #expect(shown.wasHidden && shown.owner == .editor)
        #expect(!memory.show().wasHidden, "shown already")
    }

    @Test func theRestoreBlocksTheTerminalUntilTheNextGain() async {
        let reports = Reports()
        let memory = memory(over: reports)
        reports.toolWindow = .changes
        #expect(await Poll.until { memory.owner == .toolWindow(.changes) })
        memory.hide()
        reports.toolWindow = nil
        _ = memory.show()
        memory.beginRestore(.toolWindow(.changes))
        #expect(memory.blocksTerminalSelfFocus)
        reports.toolWindow = .changes
        #expect(await Poll.until { !memory.blocksTerminalSelfFocus }, "Changes took it: the restore is over")
    }

    @Test func onlyTheTerminalsOwnRestoreLetsItTakeTheKeyboard() async {
        let reports = Reports()
        let memory = memory(over: reports)
        #expect(!memory.blocksTerminalSelfFocus, "a shown project's terminal may (its first tab)")
        reports.toolWindow = .terminal
        #expect(await Poll.until { memory.owner == .toolWindow(.terminal) })
        #expect(memory.hide(), "the terminal has the keyboard")
        #expect(memory.blocksTerminalSelfFocus, "hidden, even with the terminal as owner")
        _ = memory.show()
        memory.beginRestore(.toolWindow(.terminal))
        #expect(!memory.blocksTerminalSelfFocus)
    }
}
