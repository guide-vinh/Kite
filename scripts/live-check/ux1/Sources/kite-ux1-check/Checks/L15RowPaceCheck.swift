import Foundation
import UX1CheckCore

/// L15 (UX1-14, P6 L-P6-2): in the key window, single clicks on successive tree and Changes rows select at once
/// (the double-click gesture holds nothing back); a double click on a file row still opens a permanent tab.
@MainActor
enum L15RowPaceCheck {
    static func run(_ live: Live, _ log: SubLog) throws {
        try L1SwitchCheck.showProject(FixturePlan.projectA, live)
        try live.menu(UILabels.Menu.filesToolWindow)
        live.pause(Timing.settle)
        let treeRows = (0 ..< Limits.paceRows).map { FixturePlan.treeFileName($0) }
        try ensureExpanded(treeRows[0], live)
        try log.add(PassRules.latency("L15a", what: "tree rows clicked at a normal pace", timed: pace(treeRows, live)))
        try doubleClick("L15b", file: treeRows[1], live, log)

        try live.menu(UILabels.Menu.changesToolWindow)
        live.pause(Timing.settle)
        // Staged or not (L5 staged some): every Changes row selects the same way.
        let rows = FixturePlan.changedFiles
        try log.add(PassRules.latency("L15c", what: "Changes rows clicked at a normal pace", timed: pace(rows, live)))
        try doubleClick("L15d", file: rows[rows.count - 1], live, log)
        log.add(.needs("L15e", CheckCatalog.chevronNeed))
    }

    /// The pages folder open, so its rows are listed.
    static func ensureExpanded(_ file: String, _ live: Live) throws {
        guard (try? live.row(file)) == nil else { return } // try?: not listed means "collapsed"
        let folder = try live.row(FixturePlan.treeFolder)
        try live.click(folder.frame)
        try live.key(.rightArrow)
        live.pause(Timing.settle)
    }

    static func pace(_ files: [String], _ live: Live) throws -> [TimedSample] {
        guard let first = files.first else { return [] }
        let scope = try live.listScope(showing: first)
        var samples: [TimedSample] = []
        for file in files {
            let row = try live.row(file)
            try live.input.move(to: live.centre(row.frame))
            try samples.append(live.timedClick(at: live.centre(row.frame)) { live.isRowSelected(file, in: scope) })
            live.pause(Timing.normalPace)
        }
        return samples
    }

    static func doubleClick(_ id: String, file: String, _ live: Live, _ log: SubLog) throws {
        let row = try live.row(file)
        try live.input.move(to: live.centre(row.frame))
        live.pause(Timing.sweepStep)
        try live.input.doubleClick(at: live.centre(row.frame))
        live.pause(Timing.settle)
        let tab = UIFinders.editorTab(live.snapshot().nodes, file: file)
        log.add(tab.map {
            PassRules.expect(id, !$0.isPreview, "double click on \(file): editor tab permanent=\(!$0.isPreview)")
        } ?? .blocked(id, "no editor tab for \(file) after the double click"))
    }
}
