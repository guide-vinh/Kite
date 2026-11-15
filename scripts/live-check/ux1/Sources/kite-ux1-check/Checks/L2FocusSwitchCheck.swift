import Foundation
import UX1CheckCore

/// L2 (UX1-02): the keyboard owner before a switch A → B → A is the owner after, and typed text reaches it.
@MainActor
enum L2FocusSwitchCheck {
    static let probe = "zz"

    static func run(_ live: Live, _ log: SubLog) throws {
        let a = FixturePlan.projectA
        try L1SwitchCheck.showProject(a, live)
        try live.openInEditor(FixturePlan.editorFile)
        try live.clickInto(FocusClassifier.editorLabel)
        try roundTrip("L2a", owner: .editor, label: FocusClassifier.editorLabel, live, log)

        let row = try live.row(FixturePlan.editorFile)
        try live.click(row.frame)
        live.pause(Timing.shortSettle)
        try roundTrip("L2b", owner: .list, label: nil, live, log)

        try live.menu(UILabels.Menu.changesToolWindow)
        live.pause(Timing.settle)
        try live.clickInto(FocusClassifier.commitLabel)
        try roundTrip("L2c", owner: .commitField, label: FocusClassifier.commitLabel, live, log)
        try fallback(live, log)
    }

    /// P1's fallback row: no editor tab and the terminal hidden; the shown sidebar list has the keyboard before and
    /// after the switch. The terminal is shown again afterwards.
    static func fallback(_ live: Live, _ log: SubLog) throws {
        try live.clickInto(FocusClassifier.editorLabel)
        try live.closeFocusedTab(expecting: .editor)
        guard live.waitFor(Timing.gitTimeout, { live.textValue(FocusClassifier.editorLabel) == nil }) != nil else {
            throw Blocked(description: "L2d: the editor tab did not close")
        }
        try live.clickInto(FocusClassifier.terminalLabel)
        try live.menu(UILabels.Menu.terminalToolWindow)
        guard live.waitFor(Timing.gitTimeout, { live.textValue(FocusClassifier.terminalLabel) == nil }) != nil else {
            throw Blocked(description: "L2d: the Terminal key did not hide the terminal")
        }
        live.pause(Timing.settle)
        try roundTrip("L2d", owner: .list, label: nil, live, log)
        try live.menu(UILabels.Menu.terminalToolWindow)
        live.pause(Timing.settle)
    }

    /// Records the owner, switches to B and back, checks the owner, types the probe and checks where it went.
    static func roundTrip(_ id: String, owner: FocusOwner, label: String?, _ live: Live, _ log: SubLog) throws {
        let before = live.focus()
        guard before == owner else {
            throw Blocked(
                description: "\(id): could not give the keyboard to \(owner.rawValue) (it is with \(before.rawValue))"
            )
        }
        _ = try L1SwitchCheck.timedSwitch(to: FixturePlan.projectB, live)
        _ = try L1SwitchCheck.timedSwitch(to: FixturePlan.projectA, live)
        log.add(PassRules.focus(
            id,
            what: "after A → B → A (was \(owner.rawValue))",
            observed: live.focus(),
            allowed: [owner]
        ))
        let targetBefore = label.flatMap(live.textValue)
        let terminalBefore = live.textValue(FocusClassifier.terminalLabel)
        try live.type(probe)
        live.pause(Timing.settle)
        let targetAfter = label.flatMap(live.textValue)
        let terminalAfter = live.textValue(FocusClassifier.terminalLabel)
        if label != nil {
            log.add(PassRules.typed(
                id + "-typed",
                what: "typed after the switch",
                text: probe,
                target: (targetBefore, targetAfter),
                forbidden: (terminalBefore, terminalAfter)
            ))
        } else {
            log.add(PassRules.expect(
                id + "-typed",
                !PassRules.gained(probe, before: terminalBefore, after: terminalAfter),
                "typed after the switch: the terminal did not get \"\(probe)\""
            ))
        }
        try undoTyping(live, owner: live.focus())
        live.shoot(id, into: log)
    }

    /// Removes the probe where it went: Backspace in text views, ⌃U in the terminal; nothing in a list.
    static func undoTyping(_ live: Live, owner: FocusOwner) throws {
        switch owner {
        case .editor, .commitField, .textField:
            for _ in probe {
                try live.key(.backspace)
            }
        case .terminal:
            try live.key(.controlU)
        case .list, .none, .other:
            break
        }
        live.pause(Timing.shortSettle)
    }
}
