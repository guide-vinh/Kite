import ApplicationServices
import Foundation
import LiveCheckCore

/// A: the copy runs (the harness launched it by path, so macOS did not block it: a Gatekeeper refusal would have
/// kept it from starting), and the app menu's "About <name>" opens the standard About panel showing
/// "Version <CFBundleShortVersionString> (<CFBundleVersion>)" of the given app (read from the copy's Info.plist,
/// which the rename leaves as built). The panel is closed by its close button.
struct TerminalAboutCheck: Check {
    let id = "A"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        var verdict = TerminalVerdict()
        let plist = PlistReader.dictionary(at: context.paths.copyInfoPlist) ?? [:]
        let version = plist["CFBundleShortVersionString"] as? String ?? "?"
        let build = plist["CFBundleVersion"] as? String ?? "?"
        verdict.require(context.copyIsAlive, "the copy opens (launched by path, running)", seen: "pid \(context.pid)")
        let name = context.identity.bundleName
        let windowsBefore = Set(context.app.windows.map { CFHash($0.raw) })
        try context.gate.pressMenuItem([name, TerminalLabels.aboutItem(appName: name)])
        var panel: AXElement?
        _ = try await Waiter.until(timeout: Timing.terminalUIWait) {
            panel = context.app.windows.first { !windowsBefore.contains(CFHash($0.raw)) }
            return panel != nil
        }
        guard let panel else {
            return .fail("no About window appeared after \(name) > \(TerminalLabels.aboutItem(appName: name))")
        }
        _ = await context.screenshot(windowTitle: panel.title)
        let texts = TerminalAX.texts(under: panel)
        let shown = texts.first { $0.contains("Version") } ?? "(no version text)"
        verdict.require(
            TerminalText.aboutShowsVersion(texts, version: version, build: build),
            "About shows Version \(version) (\(build))", seen: shown
        )
        if let close = TerminalAX.closeButton(of: panel) {
            try context.gate.press(close)
        } else {
            verdict.note("the About panel has no close button; left open")
        }
        return verdict.outcome
    }
}
