import Foundation
import UX1CheckCore

/// L14, P6's rows (L-P6-3): tree, Quick Open, branch popup and Command History rows show a tooltip only when it adds:
/// none on a name shown in full, always one on a multi-line command.
@MainActor
extension L14TooltipCheck {
    static let singleCommand = "echo fixture-one"
    /// Typed as two lines (a backslash continuation), so history keeps a multi-line command.
    static let multiLineFirst = "echo fixture-two \\"
    static let multiLineSecond = "fixture-three"

    static func listRows(_ live: Live, _ log: SubLog) throws {
        try live.menu(UILabels.Menu.filesToolWindow)
        live.pause(Timing.settle)
        add("L14g", "tree row \(FixturePlan.editorFile)", tips(around: FixturePlan.editorFile, live), want: false, log)

        try live.menu(UILabels.Menu.openQuickly)
        guard live.waitFor(Timing.resultTimeout, { live.isShowing(UILabels.quickOpen) }) != nil else {
            throw Blocked(description: "Quick Open did not open")
        }
        try live.type("READ")
        live.pause(Timing.settle * 2)
        add(
            "L14h",
            "Quick Open row \(FixturePlan.editorFile)",
            tips(around: FixturePlan.editorFile, live, inRow: true),
            want: false,
            log
        )
        try live.key(.escape)
        live.pause(Timing.settle)

        try L4CardClickCheck.openBranchPopup(live)
        add("L14i", "branch popup row main", tips(around: "main", live, inRow: true), want: false, log)
        try live.key(.escape)
        live.pause(Timing.settle)
        try history(live, log)
    }

    static func history(_ live: Live, _ log: SubLog) throws {
        try live.clickInto(FocusClassifier.terminalLabel)
        try live.type(singleCommand)
        try live.key(.returnKey)
        try live.type(multiLineFirst)
        try live.key(.returnKey)
        try live.type(multiLineSecond)
        try live.key(.returnKey)
        live.pause(Timing.settle * 2)
        try live.menu(UILabels.Menu.commandHistory)
        guard live.waitFor(Timing.resultTimeout, { live.isShowing(UILabels.commandHistory) }) != nil else {
            throw Blocked(description: "Command History did not open")
        }
        live.pause(Timing.settle)
        add(
            "L14j",
            "Command History one-line command",
            tips(around: "fixture-one", live, inRow: true),
            want: false,
            log
        )
        add(
            "L14k",
            "Command History multi-line command",
            tips(around: "fixture-two", live, inRow: true),
            want: true,
            log
        )
        live.shoot("L14k", into: log)
        try live.key(.escape)
        live.pause(Timing.settle)
    }

    /// The tooltips (AX help) of the row showing `fragment`: the AXRow around it (or the element itself) and its
    /// subtree. nil when no element shows the fragment.
    static func tips(around fragment: String, _ live: Live, inRow: Bool = false) -> [String]? {
        let nodes = live.snapshot().nodes
        // inRow: card rows (Quick Open, branch popup, Command History) only, never the card's field or a button
        // outside a list; else the tree's exact name.
        guard let hit = nodes.indices.first(where: {
            let words = nodes[$0].words
            if inRow {
                return words.contains(fragment) && nodes[$0].role != "AXTextField"
                    && UIFinders.ancestor(nodes, of: $0, role: "AXRow") != nil
            }
            return words == fragment || words.hasPrefix(fragment + ",")
        }) else { return nil }
        let root = UIFinders.ancestor(nodes, of: hit, role: "AXRow") ?? hit
        return nodes.indices.filter { live.isDescendant($0, of: root, in: nodes) }
            .compactMap { nodes[$0].help }.filter { !$0.isEmpty }
    }

    static func add(_ id: String, _ what: String, _ found: [String]?, want: Bool, _ log: SubLog) {
        guard let found else { return log.add(.blocked(id, "\(what): not found in AX")) }
        log.add(PassRules.expect(
            id,
            found.isEmpty != want,
            "\(what): tooltip \(found.isEmpty ? "none" : "\(found)") "
                + "(want \(want ? "one" : "none"))"
        ))
    }
}
