import AppKit
import CoreGraphics
import Foundation
import UX1CheckCore

/// L6 (UX1-12, P6 L-P6-1): coming back from another app, one click on chrome (pill, "+", tree row, Changes row,
/// rail tile) acts; one click on the terminal or the editor text only brings the window forward. The "other app" is
/// this tool itself (it activates its own process), so no third app is touched; the guard allows the tool's PID as
/// frontmost only inside these steps, and still requires the copy's window under the point.
@MainActor
enum L6FirstClickCheck {
    /// P6: first-click activation of SwiftUI chrome needs macOS 15; macOS 14 keeps activate-only.
    static var judged: Bool {
        ProcessInfo.processInfo.isOperatingSystemAtLeast(OperatingSystemVersion(
            majorVersion: 15, minorVersion: 0, patchVersion: 0
        ))
    }

    static func run(_ live: Live, _ log: SubLog) throws {
        try L1SwitchCheck.showProject(FixturePlan.projectA, live)
        try live.menu(UILabels.Menu.filesToolWindow)
        live.pause(Timing.settle)
        try live.ensureTabs(2)
        try chrome(live, log)
        try textViews(live, log)
        try railTile(live, log)
    }

    static func add(_ sub: SubResult, _ log: SubLog) {
        log.add(judged || sub.status != .fail ? sub : SubResult(
            id: sub.id, status: .needs, reason: "needs macOS 15 to judge (macOS 14 keeps activate-only); seen: "
                + sub.reason, millis: sub.millis
        ))
    }

    static func chrome(_ live: Live, _ log: SubLog) throws {
        let strip = try live.strip()
        let target = try live.nonSelectedPill(strip)
        guard let pill = strip.frame(target) else { throw Blocked(description: "pill frame unreadable") }
        let stripScope = try live.stripScope()
        let pillSample = try awayAndBack(live) {
            try live.timedClick(at: live.centre(pill)) { live.selectedPill(in: stripScope) == target }
        }
        add(PassRules.latency("L6a", what: "first click on a pill after an app switch", timed: [pillSample]), log)

        let tabs = try live.strip()
        let plusSample = try awayAndBack(live) {
            try live.timedClick(at: live.centre(tabs.newTab)) {
                let snap = AXReader.snapshot(of: stripScope)
                guard let plus = snap.frame(UIFinders.first(snap.nodes, label: UILabels.newTab, role: "AXButton"))
                else { return false }
                return UIFinders.pills(snap.nodes, newTab: plus).count > tabs.count
            }
        }
        add(PassRules.latency("L6c", what: "first click on \"+\" after an app switch", timed: [plusSample]), log)

        try rowClick("L6b", file: FixturePlan.editorFile, rightPart: false, live, log)
        try rowClick("L6f", file: FixturePlan.treeFolder, rightPart: true, live, log)
        try live.menu(UILabels.Menu.changesToolWindow)
        live.pause(Timing.settle)
        try rowClick("L6e", file: FixturePlan.changedFiles[2], rightPart: false, live, log)
    }

    /// One click on a list row (its middle, or the empty right part) with the tool frontmost: selected?
    static func rowClick(_ id: String, file: String, rightPart: Bool, _ live: Live, _ log: SubLog) throws {
        try live.activateCopy()
        let row = try live.row(file)
        let scope = try live.listScope(showing: file)
        let point = rightPart
            ? CGPoint(x: row.frame.maxX - Limits.rowRightInset, y: row.frame.midY) : live.centre(row.frame)
        let sample = try awayAndBack(live) {
            try live.timedClick(at: point) { live.isRowSelected(file, in: scope) }
        }
        let place = rightPart ? "the empty right part of" : "a"
        add(
            PassRules.latency(id, what: "first click on \(place) row (\(file)) after an app switch", timed: [sample]),
            log
        )
    }

    /// The terminal and the editor text: a first click only activates (no typed text, no caret move, no selection).
    static func textViews(_ live: Live, _ log: SubLog) throws {
        try live.activateCopy()
        try live.menu(UILabels.Menu.filesToolWindow)
        live.pause(Timing.settle)
        try live.openInEditor(FixturePlan.editorFile)
        for (id, label) in [("L6g", FocusClassifier.terminalLabel), ("L6h", FocusClassifier.editorLabel)] {
            try live.clickInto(label)
            let area = try live.textArea(label)
            guard let frame = area.node.frame else { throw Blocked(description: "\(label) frame unreadable") }
            let before = (value: area.node.value, selection: live.ax.focusedSelection())
            // A point away from the caret the first click placed, so a caret move would show.
            let point = CGPoint(x: frame.midX, y: frame.midY)
            _ = try awayAndBack(live) {
                try live.input.click(at: point)
                return TimedSample(millis: nil, probeCost: 0)
            }
            live.pause(Timing.settle)
            let after = (value: live.textValue(label), selection: live.ax.focusedSelection())
            let same = before.value == after.value && before.selection.range == after.selection.range
                && (after.selection.text ?? "").isEmpty
            add(
                PassRules.expect(
                    id,
                    same,
                    "first click on the \(label) after an app switch: text, caret and selection "
                        + "unchanged=\(same) (range \(before.selection.range ?? "-") → \(after.selection.range ?? "-"))"
                ),
                log
            )
        }
    }

    static func railTile(_ live: Live, _ log: SubLog) throws {
        try live.activateCopy()
        let tile = try live.tile(FixturePlan.projectB)
        let sample = try awayAndBack(live) {
            try live.timedClick(at: live.centre(tile)) { live.ax.mainTitle.contains(FixturePlan.projectB) }
        }
        add(PassRules.latency("L6d", what: "first click on a rail tile after an app switch", timed: [sample]), log)
        try live.activateCopy()
        try L1SwitchCheck.showProject(FixturePlan.projectA, live)
    }

    /// Makes the tool frontmost, runs `click` (allowed with the tool frontmost), restores the guard. Throws `Blocked`
    /// when the system refused to make the tool frontmost (the check is then not judged).
    static func awayAndBack(_ live: Live, _ click: () throws -> TimedSample) throws -> TimedSample {
        let own = ProcessInfo.processInfo.processIdentifier
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApplication.shared.activate()
        guard live.waitFor(Timing.resultTimeout, { NSWorkspace.shared.frontmostApplication?.processIdentifier == own })
            != nil
        else {
            throw Blocked(description: "the system did not make the tool frontmost (cooperative activation), so no "
                + "\"other app\" state could be made")
        }
        live.input.frontGuard.extraFrontmostPID = own
        defer { live.input.frontGuard.extraFrontmostPID = nil }
        return try click()
    }
}
