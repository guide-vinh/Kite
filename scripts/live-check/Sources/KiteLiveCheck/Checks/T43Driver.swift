import ApplicationServices
import Foundation
import LiveCheckCore

/// Driving the copy for the step 43 checks, built on Peer 5's `TerminalDriver` (and through it Peer 3's
/// `V1Workspace`): terminal pills by index (strip order), their selection (`AXSelected`, or value 1), their tooltip
/// (`AXHelp`: the full session title, readable without hovering), the copy's own settings domain, and the shell's
/// folders. Rename fields are in `T43Driver+Rename`. Every event goes through `InputGate`.
@MainActor
struct T43Driver {
    let context: CheckContext
    let terminal: TerminalDriver

    init(context: CheckContext) {
        self.context = context
        terminal = TerminalDriver(context: context)
    }

    var workspace: V1Workspace {
        terminal.workspace
    }

    func pills() throws -> [AXElement] {
        try terminal.pills(in: terminal.window())
    }

    func pill(_ index: Int) throws -> AXElement {
        let all = try pills()
        guard all.indices.contains(index) else {
            throw V1CheckError.notFound("terminal pill \(index + 1) (\(all.count) pills)")
        }
        return all[index]
    }

    /// A pill is the selected one: SwiftUI's selected trait reaches AX as `AXSelected` (or as value 1).
    func isSelected(_ pill: AXElement) -> Bool {
        pill.bool(kAXSelectedAttribute) == true || pill.valueText == "1"
    }

    func selectedIndex() throws -> Int? {
        try pills().firstIndex(where: isSelected)
    }

    /// Selects pill `index` by AXPress (its default action selects) and waits until it is the selected one.
    func select(_ index: Int) async throws {
        try context.gate.press(pill(index))
        guard try await Waiter.until(timeout: Timing.terminalUIWait, { try selectedIndex() == index }) else {
            throw V1CheckError.timedOut("terminal pill \(index + 1) selected after AXPress")
        }
        try await Waiter.pause(Timing.stripSettle)
    }

    /// The pill's tooltip (its full session title): the pill's own `AXHelp`, else the first one inside it.
    func tooltip(of pill: AXElement) -> String? {
        if let help = pill.help, !help.isEmpty {
            return help
        }
        return AXSearch.all(AXQuery(), under: pill).compactMap(\.help).first { !$0.isEmpty }
    }

    /// Waits until pill `index`'s tooltip satisfies `test`; returns the last one read.
    func waitForTooltip(_ index: Int, _ test: (String?) -> Bool) async throws -> String? {
        var last: String?
        _ = try await Waiter.until(timeout: Timing.t43TitleWait) {
            last = try tooltip(of: pill(index))
            return test(last)
        }
        return last
    }

    /// The title pill `index` shows without a custom name: its tooltip's session title by the step 43 rule.
    func automaticTitle(_ index: Int) throws -> String? {
        try tooltip(of: pill(index)).map { T43TitleRule.expectedDisplay(sessionTitle: $0, shell: shellName) }
    }

    /// The account's login shell's name (the app resolves the same: `$SHELL`, else the user database).
    var shellName: String {
        if let entry = getpwuid(getuid()), let shell = entry.pointee.pw_shell {
            return T43TitleRule.shellName(path: String(cString: shell))
        }
        return T43TitleRule.shellName(path: ProcessInfo.processInfo.environment["SHELL"])
    }

    /// Prints the shell's folder name as `T43-pwd:<name>` and waits for it in the Kite terminal's text.
    func showsFolder(_ name: String) async throws -> Bool {
        try await workspace.run("printf 'T43-pwd:%s\\n' \"${PWD##*/}\"")
        return try await workspace.waitForText { $0.contains("T43-pwd:\(name)") }
    }

    /// A folder under the fixtures that the step 43 checks make (and remove afterwards).
    func makeFolder(_ relative: String) throws -> URL {
        let url = context.fixture(relative)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func removeFixture(_ relative: String) {
        let url = context.fixture(relative)
        do {
            if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }
        } catch {
            context.log("cleanup: could not remove \(relative): \(error.localizedDescription)")
        }
    }

    // MARK: The copy's own settings domain

    /// Deletes `key` from the copy's domain (never another domain).
    func deletePref(_ key: String) async {
        do {
            let domain = context.identity.bundleID
            try CleanupPathPolicy(identity: context.identity).validate(domain)
            let result = try await context.tools.shell.run(context.tools.tool("defaults"), ["delete", domain, key])
            context.log("defaults delete \(key): exit \(result.status)")
        } catch {
            context.log("defaults delete \(key): \(error.localizedDescription)")
        }
    }

    /// Ends a check: closes every project (`TerminalDriver.finish`), then drops the copy's record of open terminal
    /// tabs, so a later check that opens the same fixture gets one fresh tab, not this check's tabs and names.
    func finishClean() async {
        await terminal.finish()
        await deletePref(T43Labels.openTabsKey)
    }

    /// Switches Settings > Terminal > "Kite terminal (beta)" to `on` (new tabs use that engine); returns its state
    /// before.
    @discardableResult
    func setKiteEngine(_ on: Bool) async throws -> Bool {
        let window = try await terminal.openSettings()
        let query = AXQuery(role: kAXCheckBoxRole, label: TerminalLabels.kiteEngineSwitch)
        _ = try await terminal.showTab(TerminalLabels.terminalTab, in: window, ready: query)
        let before = terminal.switchIsOn(TerminalLabels.kiteEngineSwitch, in: window) ?? false
        try await terminal.setSwitch(TerminalLabels.kiteEngineSwitch, on: on, in: window)
        try await terminal.closeSettings()
        return before
    }

    /// Sets Settings > General > "Restore terminal tabs"; returns its state before.
    @discardableResult
    func setRestoreTabs(_ on: Bool) async throws -> Bool {
        let window = try await terminal.openSettings()
        let query = AXQuery(role: kAXCheckBoxRole, label: T43Labels.restoreTabsSwitch)
        _ = try await terminal.showTab(TerminalLabels.generalTab, in: window, ready: query)
        let before = terminal.switchIsOn(T43Labels.restoreTabsSwitch, in: window) ?? true
        try await terminal.setSwitch(T43Labels.restoreTabsSwitch, on: on, in: window)
        try await terminal.closeSettings()
        return before
    }
}
