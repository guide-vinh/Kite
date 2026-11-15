import Foundation
import UX1CheckCore

/// L3 (UX1-03): with no editor tab, hiding or leaving a focused tool window gives the keyboard to the terminal (or
/// the shown list when the terminal is hidden), never to nobody. Runs first, in project B (no file opened yet).
@MainActor
enum L3NoEditorFocusCheck {
    static func run(_ live: Live, _ log: SubLog) throws {
        try L1SwitchCheck.showProject(FixturePlan.projectB, live)
        guard live.textValue(FocusClassifier.editorLabel) == nil else {
            throw Blocked(description: "\(FixturePlan.projectB) already has an editor tab")
        }
        // a) Files key twice: shows and focuses the tree, then hides it.
        try live.menu(UILabels.Menu.filesToolWindow)
        live.pause(Timing.settle)
        if live.focus() != .list {
            try live.menu(UILabels.Menu.filesToolWindow); live.pause(Timing.settle)
        }
        try live.menu(UILabels.Menu.filesToolWindow)
        live.pause(Timing.settle)
        try judge("L3a", what: "Files key twice", allowed: [.terminal], live, log)
        // b) Files key, then Esc in Files.
        try live.menu(UILabels.Menu.filesToolWindow)
        live.pause(Timing.settle)
        try live.key(.escape)
        live.pause(Timing.settle)
        try judge("L3b", what: "Esc in Files", allowed: [.terminal], live, log)
        // c) Changes key, then Esc in Changes.
        try live.menu(UILabels.Menu.changesToolWindow)
        live.pause(Timing.settle)
        try live.key(.escape)
        live.pause(Timing.settle)
        try judge("L3c", what: "Esc in Changes", allowed: [.terminal], live, log)
        // d) the focused terminal hidden by its key: the shown list gets the keyboard.
        try live.clickInto(FocusClassifier.terminalLabel)
        try live.menu(UILabels.Menu.terminalToolWindow)
        live.pause(Timing.settle)
        log.add(PassRules.focus(
            "L3d",
            what: "Terminal key on the focused terminal",
            observed: live.focus(),
            allowed: [.list]
        ))
        live.shoot("L3d", into: log)
        try live.menu(UILabels.Menu.terminalToolWindow)
        live.pause(Timing.settle)
    }

    /// Owner check, then "zz" into the terminal (its AX value must gain it), cleared with ⌃U.
    static func judge(_ id: String, what: String, allowed: Set<FocusOwner>, _ live: Live, _ log: SubLog) throws {
        let owner = live.focus()
        log.add(PassRules.focus(id, what: what, observed: owner, allowed: allowed))
        guard owner == .terminal else { return }
        let before = live.textValue(FocusClassifier.terminalLabel)
        try live.type(L2FocusSwitchCheck.probe)
        live.pause(Timing.settle)
        let after = live.textValue(FocusClassifier.terminalLabel)
        log.add(PassRules.typed(id + "-typed", what: what, text: L2FocusSwitchCheck.probe, target: (before, after)))
        try live.key(.controlU)
        live.pause(Timing.shortSettle)
    }
}
