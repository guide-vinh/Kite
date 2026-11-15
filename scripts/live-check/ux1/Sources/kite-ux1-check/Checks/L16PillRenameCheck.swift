import Foundation
import UX1CheckCore

/// L16 (UX1-12 side effect, P6 L-P6-4): a double click on a pill renames in the key window; from another app it may
/// rename or only select (both accepted: the tool records which).
@MainActor
enum L16PillRenameCheck {
    static func run(_ live: Live, _ log: SubLog) throws {
        try L1SwitchCheck.showProject(FixturePlan.projectA, live)
        try live.ensureTabs(2)
        let renaming = try rename(live, fromOtherApp: false)
        log.add(PassRules.expect(
            "L16a", renaming.field && renaming.nameSelected,
            "key window: rename field shown=\(renaming.field), name selected=\(renaming.nameSelected)"
        ))
        live.shoot("L16a", into: log)
        if renaming.field {
            try live.key(.escape)
        }
        live.pause(Timing.settle)

        let other = try rename(live, fromOtherApp: true)
        let seen = other.field ? "renames (field shown)" : "only selects (no field)"
        log.add(SubResult(
            id: "L16b",
            status: .pass,
            reason: "from another app a double click on a pill \(seen); "
                + "both accepted (P6), recorded"
        ))
        if other.field {
            try live.key(.escape)
        }
        try live.activateCopy()
    }

    /// Double clicks a non-selected pill; reports whether a text field took the keyboard with all its text selected.
    static func rename(_ live: Live, fromOtherApp: Bool) throws -> (field: Bool, nameSelected: Bool) {
        let strip = try live.strip()
        let target = try live.nonSelectedPill(strip)
        guard let pill = strip.frame(target) else { throw Blocked(description: "pill frame unreadable") }
        try live.input.move(to: live.centre(pill))
        live.pause(Timing.sweepStep)
        if fromOtherApp {
            _ = try L6FirstClickCheck.awayAndBack(live) {
                try live.input.doubleClick(at: live.centre(pill))
                return TimedSample(millis: nil, probeCost: 0)
            }
        } else {
            try live.input.doubleClick(at: live.centre(pill))
        }
        let field = live.waitFor(Timing.resultTimeout) { live.focus() == .textField } != nil
        guard field, let node = live.ax.focusedNode() else { return (false, false) }
        let selected = live.ax.focusedSelection().text
        return (true, selected != nil && selected == node.value && !(node.value ?? "").isEmpty)
    }
}
