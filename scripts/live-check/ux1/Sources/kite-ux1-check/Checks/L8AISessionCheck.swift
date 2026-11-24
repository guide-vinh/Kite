import Foundation
import UX1CheckCore

/// L8 (UX1-10): New AI Session opens its tab at once; the tool check runs alongside. S1: `claude` is only an alias
/// (the slow login-shell probe path): the alias runs once the probe answers. S3: no `claude`: notice, nothing typed.
@MainActor
enum L8AISessionCheck {
    static func run(_ live: Live, _ log: SubLog, toolExists: Bool) throws {
        let prefix = toolExists ? "L8" : "L8-S3"
        try L1SwitchCheck.showProject(toolExists ? FixturePlan.projectA : FixturePlan.windowOne, live)
        let strip = try live.strip()
        guard let sparkle = strip.snapshot.frame(UIFinders.first(
            strip.snapshot.nodes,
            label: UILabels.newAISession,
            role: "AXButton"
        )) else {
            throw Blocked(description: "the \"\(UILabels.newAISession)\" button is not in the AX tree")
        }
        let scope = try live.stripScope()
        let before = strip.count
        try live.input.move(to: live.centre(sparkle))
        live.pause(Timing.sweepStep)
        let sample = try live.timedClick(at: live.centre(sparkle)) {
            let snap = AXReader.snapshot(of: scope)
            guard let plus = snap.frame(UIFinders.first(snap.nodes, label: UILabels.newTab, role: "AXButton"))
            else { return false }
            return UIFinders.pills(snap.nodes, newTab: plus).count > before
        }
        log.add(PassRules.latency(prefix + "a", what: "New AI Session tab visible", timed: [sample]))
        live.shoot(prefix, into: log)
        if toolExists {
            let ran = live.waitFor(Timing.probeTimeout) {
                PassRules.gained(
                    FixturePlan.aliasMarker,
                    before: "",
                    after: live.textValue(FocusClassifier.terminalLabel)
                )
            } != nil
            log.add(PassRules.expect(
                prefix + "b",
                ran,
                "the alias-only `claude` ran in the new tab once the probe answered: \(ran)"
            ))
        } else {
            let notice = live.waitFor(Timing.probeTimeout) { live.showsText(UILabels.aiToolNotFoundFragment) } != nil
            let typed = (live.textValue(FocusClassifier.terminalLabel) ?? "").contains("claude")
            log.add(PassRules.expect(
                prefix + "b",
                notice && !typed,
                "no `claude`: not-found notice shown=\(notice), command typed=\(typed)"
            ))
        }
        live.shoot(prefix + "-after", into: log)
    }
}
