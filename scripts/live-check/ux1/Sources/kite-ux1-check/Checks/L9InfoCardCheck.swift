import AppKit
import CoreGraphics
import Foundation
import UX1CheckCore

/// L9 (UX1-11): the editor Info card (a non-activating child panel: one more on-screen window of the copy) never
/// takes the keyboard from the editor and never eats a click.
@MainActor
enum L9InfoCardCheck {
    static func run(_ live: Live, _ log: SubLog) throws {
        try L1SwitchCheck.showProject(FixturePlan.projectA, live)
        try live.openInEditor(FixturePlan.editorFile)
        try live.clickInto(FocusClassifier.editorLabel)
        let snap = live.snapshot()
        guard let info = snap.frame(UIFinders.first(snap.nodes, label: UILabels.editorInfo, role: "AXButton")) else {
            throw Blocked(description: "the editor's \"\(UILabels.editorInfo)\" button is not in the AX tree")
        }
        let base = Screens.windowNumbers(pid: live.pid).count
        let isOpen = { Screens.windowNumbers(pid: live.pid).count > base }

        // a) open, click in the text once: card gone, caret placed, typing reaches the editor.
        try open(info, isOpen, live)
        log.add(PassRules.focus("L9a-open", what: "Info card open", observed: live.focus(), allowed: [.editor]))
        let textBefore = live.textValue(FocusClassifier.editorLabel)
        try live.clickInto(FocusClassifier.editorLabel)
        let closed = !isOpen()
        try live.type(L2FocusSwitchCheck.probe)
        live.pause(Timing.settle)
        let typed = PassRules.gained(
            L2FocusSwitchCheck.probe,
            before: textBefore,
            after: live.textValue(FocusClassifier.editorLabel)
        )
        log.add(PassRules.expect(
            "L9a",
            closed && typed,
            "one click in the text: card closed=\(closed), \"zz\" in the editor=\(typed)"
        ))
        try L2FocusSwitchCheck.undoTyping(live, owner: live.focus())

        // b) open, click Info: closed and stays closed.
        try open(info, isOpen, live)
        try live.input.click(at: live.centre(info))
        live.pause(Timing.staysClosed)
        log.add(PassRules.expect(
            "L9b",
            !isOpen(),
            "click Info while open: closed and still closed after \(Timing.staysClosed) s"
        ))

        // c) open, Esc: closed, editor keeps the keyboard.
        try open(info, isOpen, live)
        try live.key(.escape)
        live.pause(Timing.settle)
        log.add(PassRules.expect(
            "L9c",
            !isOpen() && live.focus() == .editor,
            "Esc: card closed=\(!isOpen()), owner \(live.focus().rawValue)"
        ))

        // d) open, the tool takes the front (⌘-Tab away): closed.
        try open(info, isOpen, live)
        let own = ProcessInfo.processInfo.processIdentifier
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApplication.shared.activate()
        if live
            .waitFor(Timing.resultTimeout, { NSWorkspace.shared.frontmostApplication?.processIdentifier == own }) ==
            nil
        {
            log.add(.blocked("L9d", "the system did not make the tool frontmost (cooperative activation)"))
        } else {
            live.pause(Timing.settle)
            log.add(PassRules.expect("L9d", !isOpen(), "app switch away with the card open: closed=\(!isOpen())"))
        }
        try live.activateCopy()
    }

    static func open(_ info: CGRect, _ isOpen: () -> Bool, _ live: Live) throws {
        try live.input.move(to: live.centre(info))
        live.pause(Timing.sweepStep)
        try live.input.click(at: live.centre(info))
        guard live.waitFor(Timing.resultTimeout, isOpen) != nil
        else { throw Blocked(description: "the Info card did not open (no new window)") }
        live.pause(Timing.settle)
    }
}
