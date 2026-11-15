import Foundation
import UX1CheckCore

/// L14 (UX1-15, 13; P4's rows): a native tooltip (AX help) only where it adds something: none on text shown in full,
/// one on a truncated pill title. The branch button's cursor shape is not in AX: a person checks it.
@MainActor
enum L14TooltipCheck {
    /// Short enough to show in full in a pill, a Changes row or the branch line.
    static let shortText = 24
    static let longTitle = String(repeating: "long fixture title ", count: 8)

    static func run(_ live: Live, _ log: SubLog) throws {
        try L1SwitchCheck.showProject(FixturePlan.projectA, live)
        try live.menu(UILabels.Menu.changesToolWindow)
        live.pause(Timing.settle)
        let strip = try live.strip()
        let nodes = strip.snapshot.nodes
        let shortPills = strip.pills.filter { nodes[$0].label.count <= shortText }
        let pillTips = shortPills.filter { !(nodes[$0].help ?? "").isEmpty }.map { nodes[$0].label }
        log.add(shortPills.isEmpty
            ? .blocked("L14a", "no pill with a short title to judge")
            : PassRules.expect("L14a", pillTips.isEmpty, "short pills with a tooltip: \(pillTips)"))
        let branch = nodes.first { $0.role == "AXButton" && $0.label.hasPrefix("main") }
        log.add(branch.map {
            PassRules.expect("L14b", ($0.help ?? "").isEmpty, "branch button tooltip: \($0.help ?? "none")")
        } ?? .blocked("L14b", "the branch button (main) not found"))
        let row = try live.row(FixturePlan.changedFiles[1])
        let rowTip = row.snapshot.nodes.indices.filter {
            live.isDescendant($0, of: row.index, in: row.snapshot.nodes)
        }.compactMap { row.snapshot.nodes[$0].help }.filter { !$0.isEmpty }
        log.add(PassRules.expect(
            "L14c",
            rowTip.isEmpty,
            "Changes row \(FixturePlan.changedFiles[1]) tooltips: \(rowTip)"
        ))
        try editorTab(live, log)
        try longPill(live, log)
        log.add(.needs("L14d", CheckCatalog.cursorNeed))
        try listRows(live, log)
        log.add(.needs("L14l", CheckCatalog.narrowNeed))
    }

    /// A root-level file's editor tab shows its whole name: no tooltip.
    static func editorTab(_ live: Live, _ log: SubLog) throws {
        try live.menu(UILabels.Menu.filesToolWindow)
        live.pause(Timing.settle)
        try live.openInEditor(FixturePlan.editorFile)
        let nodes = live.snapshot().nodes
        guard let tab = nodes.first(where: { $0.role == "AXButton" && $0.label.hasPrefix(FixturePlan.editorFile) })
        else {
            throw Blocked(description: "no editor tab button for \(FixturePlan.editorFile)")
        }
        log.add(PassRules.expect(
            "L14f",
            (tab.help ?? "").isEmpty,
            "root-level editor tab tooltip: \(tab.help ?? "none")"
        ))
    }

    /// The selected pill gets a long title from its own shell; its truncated text should now carry the tooltip.
    static func longPill(_ live: Live, _ log: SubLog) throws {
        try live.clickInto(FocusClassifier.terminalLabel)
        try live.type("printf '\\033]0;%s\\007' '\(longTitle)'")
        try live.key(.returnKey)
        live.pause(Timing.settle * 2)
        let strip = try live.strip()
        guard let selected = strip.selected else { throw Blocked(description: "no selected pill") }
        let node = strip.snapshot.nodes[strip.pills[selected]]
        guard node.label.contains("long fixture title") else {
            throw Blocked(description: "the selected pill did not take the long title (label \(node.label))")
        }
        log.add(PassRules.expect(
            "L14e",
            !(node.help ?? "").isEmpty,
            "truncated long pill title has a tooltip: \(!(node.help ?? "").isEmpty)"
        ))
        live.shoot("L14e", into: log)
    }
}
