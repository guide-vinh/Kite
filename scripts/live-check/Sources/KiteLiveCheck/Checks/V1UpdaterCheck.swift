import AppKit
import ApplicationServices
import Foundation
import LiveCheckCore

/// V1.updater (brief LC2-p5 item 3): the Release copy has its updater, and the harness turned its automatic checks off.
/// (1) Info.plist: `SUFeedURL` and `SUPublicEDKey` present (presence only; `AppEnvironment+Updates` starts the updater
/// with both). (2) Sparkle off, read back from the copy's Info.plist and preferences domain (`UpdaterOffReading`:
/// `SUEnableAutomaticChecks` and `SUAutomaticallyUpdate` NO, Kite's `updates.checksAutomatically` false). (3) No
/// internet socket of the copy's process tree once it is `Timing.updaterLaunchQuiet` old. (4) The app menu's Check for
/// Updates… exists, read by AX and never pressed (pressing it would make a network call); its enabled state is
/// reported. (5) No socket after the menu read and at the end. Any socket also stops the run (`NetworkAssert`).
struct V1UpdaterCheck: Check {
    let id = "V1.updater"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        var verdict = TerminalVerdict()
        let info = PlistReader.dictionary(at: context.paths.copyInfoPlist) ?? [:]
        let plist = V1UpdaterPlist(infoDictionary: info)
        verdict.require(plist.hasUpdater, "Info.plist: feed URL and public key present", seen: plist.summary)
        let off = try await CopyUpdaterSeeder(paths: context.paths, tools: context.tools, console: context.console)
            .read()
        verdict.require(off.isOff, "Sparkle's automatic checks and updates off in the copy", seen: off.summary)
        try await waitForLaunchQuiet(context)
        await requireNoSocket(context, "\(Timing.updaterLaunchQuiet) after launch", &verdict)
        readMenuItem(context, &verdict)
        await requireNoSocket(context, "after the menu read", &verdict)
        await requireNoSocket(context, "at the end", &verdict)
        let lines = ["Info.plist: \(plist.summary)"] + off.plistLines + off.defaultsLines + verdict.evidence
            + verdict.failures.map { "FAILED: \($0)" }
        verdict.note("readout \(L2Evidence(context: context).readout(lines))")
        return verdict.outcome
    }

    /// Waits until the copy's process is at least `Timing.updaterLaunchQuiet` old (its `launchDate`).
    private func waitForLaunchQuiet(_ context: CheckContext) async throws {
        guard let launched = NSRunningApplication(processIdentifier: context.pid)?.launchDate else {
            context.log("launch date unknown; waiting the full \(Timing.updaterLaunchQuiet)")
            try await Waiter.pause(Timing.updaterLaunchQuiet)
            return
        }
        let left = Timing.updaterLaunchQuiet - .seconds(Date().timeIntervalSince(launched))
        if left > .zero {
            try await Waiter.pause(left)
        }
    }

    @MainActor
    private func requireNoSocket(_ context: CheckContext, _ when: String, _ verdict: inout TerminalVerdict) async {
        let reading = await NetworkProbe(tools: context.tools).sample(pid: context.pid)
        verdict.require(
            !reading.hasSockets && !reading.isUnreadable,
            "no internet socket of the copy's process tree \(when)", seen: reading.summary
        )
    }

    /// Reads the app menu's Check for Updates… (never pressed): it must exist; `AXEnabled` is reported.
    @MainActor
    private func readMenuItem(_ context: CheckContext, _ verdict: inout TerminalVerdict) {
        let path = [context.identity.bundleName, V1UpdaterLabels.checkForUpdatesItem]
        let shown = path.joined(separator: " > ")
        guard let item = AXSearch.menuItem(path: path, in: context.app) else {
            verdict.require(false, "the menu item \(shown) exists (read by AX, not pressed)", seen: "not found")
            return
        }
        verdict.require(true, "the menu item \(shown) exists (read by AX, not pressed)", seen: "found")
        verdict.note("\(shown) AXEnabled \(item.isEnabled.map(String.init) ?? "unreadable") (reported, not pressed)")
    }
}
