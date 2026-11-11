import AppKit
import ApplicationServices
import Foundation
import LiveCheckCore

/// V1.updater: the Release copy's updater is inert as the app source defines it (`AppEnvironment+Updates`: no updater
/// without both `SUFeedURL` and `SUPublicEDKey`; `UpdateCommands`: Check for Updates… then disabled;
/// `UpdatesSettingsSection`: the switch's hint says updates are off in this build). (1) Info.plist: feed present, key
/// absent or empty (presence only). (2) Network sample once the copy is `Timing.updaterLaunchQuiet` old. (3) The app
/// menu item read by AX: it must exist and be disabled; an enabled item is the failure and is never pressed (it would
/// make a network call). (4) Network sample. (5) Settings > General: the switch is found, its value and enabled
/// state are reported, and the inert hint shows (not the running updater's). (6) Network sample at the end. Any
/// socket fails the check.
struct V1UpdaterCheck: Check {
    let id = "V1.updater"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        var verdict = TerminalVerdict()
        let plist = V1UpdaterPlist(infoDictionary: PlistReader.dictionary(at: context.paths.copyInfoPlist) ?? [:])
        verdict.require(plist.isInert, "Info.plist: feed URL present, public key absent or empty", seen: plist.summary)
        try await waitForLaunchQuiet(context)
        await requireNoSocket(context, "\(Timing.updaterLaunchQuiet) after launch", &verdict)
        let menuEnabled = readMenuItem(context, &verdict)
        await requireNoSocket(context, "after the menu read", &verdict)
        if menuEnabled != true {
            try await readSettings(context, &verdict)
        } else {
            verdict.note("Settings not opened: the menu item was already enabled")
        }
        await requireNoSocket(context, "at the end", &verdict)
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
            "no internet socket of pid \(context.pid) \(when)", seen: reading.summary
        )
    }

    /// Reads the app menu's Check for Updates… (never pressed). Returns its `AXEnabled`, `nil` when absent/unread.
    @MainActor
    private func readMenuItem(_ context: CheckContext, _ verdict: inout TerminalVerdict) -> Bool? {
        let path = [context.identity.bundleName, V1UpdaterLabels.checkForUpdatesItem]
        guard let item = AXSearch.menuItem(path: path, in: context.app) else {
            verdict.require(false, "the menu item \(path.joined(separator: " > ")) exists", seen: "not found")
            return nil
        }
        let enabled = item.isEnabled
        verdict.require(
            enabled == false,
            "\(path.joined(separator: " > ")) is disabled (read by AX, not pressed)",
            seen: "AXEnabled \(enabled.map(String.init) ?? "unreadable")"
        )
        return enabled
    }

    @MainActor
    private func readSettings(_ context: CheckContext, _ verdict: inout TerminalVerdict) async throws {
        let driver = TerminalDriver(context: context)
        let window = try await driver.openSettings()
        let query = AXQuery(role: kAXCheckBoxRole, label: V1UpdaterLabels.automaticSwitch)
        let toggle = try await driver.showTab(TerminalLabels.generalTab, in: window, ready: query)
        _ = await context.screenshot(windowTitle: window.title)
        let texts = TerminalAX.texts(under: window)
        let hint = texts.first { text in
            text.contains(V1UpdaterLabels.unavailableHint) || text.contains(V1UpdaterLabels.availableHint)
        }
        verdict.require(
            V1UpdaterLabels.showsInertHint(texts),
            "Settings > General \"\(V1UpdaterLabels.automaticSwitch)\" says updates are off in this build",
            seen: hint ?? "no updates hint"
        )
        verdict.note(
            "switch value \(toggle.valueText ?? "unreadable"), AXEnabled "
                + "\(toggle.isEnabled.map(String.init) ?? "unreadable") (reported, not judged: the app keeps the "
                + "setting without an updater)"
        )
        try await driver.closeSettings()
    }
}
