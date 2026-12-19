import Foundation
import LiveCheckCore

/// AR.sparkle (SPARKLEINSTALL): AUTORESUME through Sparkle's real install and relaunch, not the hook's stand-in. Three
/// claude stubs with Claude pid files run in three panel tabs; the copy's local feed offers its next build
/// (`SparkleInstallDriver`). Check for Updates… (hook), Install Update, Install and Relaunch and any question Kite asks
/// are answered through the hook; Sparkle's installer replaces the copy and relaunches it through Launch Services (no
/// harness arguments: the relaunched copy is only read). Each restored tab must then run `claude --resume <its id>`.
struct SparkleInstallCheck: Check {
    let id = "AR.sparkle"
    private static let sessions = [
        (name: "spone", id: "7a3c1e9b-0d2f-4b6a-8c1e-2f3a4b5c6d7e"),
        (name: "sptwo", id: "1f2e3d4c-5b6a-4978-8a1b-c2d3e4f5a6b7"),
        (name: "spthree", id: "9e8d7c6b-5a49-4382-b1c0-d9e8f7a6b5c4"),
    ]

    private static let storedNil = "null"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = SparkleInstallDriver(context: context)
        let relaunch = driver.relaunch
        var originalBuild: String?
        return try await relaunch.t43.terminal.session(cleanup: {
            await cleanup(driver, originalBuild: originalBuild)
        }, { verdict in
            if context.copyIsAlive {
                try await context.quitCopy()
            }
            let build = try await relaunch.build()
            originalBuild = build
            guard let next = UpdateRelaunchFixture.nextBuild(after: build) else {
                throw V1CheckError.notFound("a numeric CFBundleVersion in the copy (\(build))")
            }
            try await driver.prepareCopy()
            try await driver.publishUpdate(build: next)
            let probed = try await driver.requireFixtureShellFromLaunchServices()
            verdict.require(true, "a Launch Services launch of the copy gets the fixture shell", seen: probed)
            try await relaunch.relaunchWithFixtureShell()
            try await relaunch.t43.terminal.openKite([FixtureContents.inSyncRepo])
            let claude = try await relaunch.resolvedClaude()
            let stubPath = relaunch.stubs.layout.script(.claude).path
            verdict.require(claude == stubPath, "claude resolves to the stub in the copy's tabs", seen: claude ?? "-")
            guard claude == stubPath else { return } // Never install into a resume that could reach another claude.
            try await startStubs(relaunch)
            try relaunch.clearResumedStubCue()
            try await beforeInstall(relaunch, &verdict)
            try await install(driver, &verdict)
            try await afterInstall(driver, next: next, from: build, &verdict)
        })
    }

    @MainActor
    private func startStubs(_ relaunch: UpdateRelaunchDriver) async throws {
        let folder = relaunch.context.paths.fixtures.appending(path: FixtureContents.inSyncRepo)
        for (offset, session) in Self.sessions.enumerated() {
            if offset > 0 {
                _ = try await relaunch.t43.terminal.newTab()
            }
            try await relaunch.startStub(session.name, sessionID: session.id, cwd: folder)
        }
    }

    @MainActor
    private func beforeInstall(_ relaunch: UpdateRelaunchDriver, _ verdict: inout TerminalVerdict) async throws {
        let ids = Self.sessions.map(\.id)
        var tabs = ""
        let known = try await Waiter.until(timeout: Timing.updateRelaunchFactsWait) {
            tabs = try await relaunch.pref(UpdateRelaunchLabels.openTabsKey) ?? ""
            return ids.allSatisfy(tabs.contains)
        }
        verdict.require(known, "the tabs' record names all three session ids", seen: tabs)
        relaunch.writeEvidence("sp-open-tabs.json", text: tabs)
    }

    /// Check for Updates… through the hook, then Sparkle's own buttons; answers Kite's questions until the copy quits.
    @MainActor
    private func install(_ driver: SparkleInstallDriver, _ verdict: inout TerminalVerdict) async throws {
        let context = driver.context
        let checking = try await Waiter.until(timeout: Timing.sparkleWindowWait) {
            try await context.gate.checkForUpdatesThroughHook().isDone
        }
        verdict.require(checking, "Check for Updates… starts the copy's real updater", seen: "\(checking)")
        guard checking else { return }
        let offered = try await driver.press(SparkleLabels.installUpdate)
        verdict.require(
            offered, "Sparkle offers the local update (\"\(SparkleLabels.installUpdate)\")", seen: "\(offered)"
        )
        guard offered else { return }
        let ready = try await driver.press(SparkleLabels.installAndRelaunch)
        verdict.require(
            ready, "the update is downloaded and checked (\"\(SparkleLabels.installAndRelaunch)\")", seen: "\(ready)"
        )
        guard ready else { return }
        var marker = ""
        let quit = try await Waiter.until(timeout: Timing.updateRelaunchQuitWait) {
            if let written = try await driver.relaunch.pref(UpdateRelaunchLabels.markerKey), written != Self.storedNil {
                marker = written
            }
            try await answerQuestions(driver)
            return !context.copyIsAlive
        }
        verdict.require(quit, "the copy quits for Sparkle's install", seen: quit ? "quit" : "runs")
        let named = (0 ..< Self.sessions.count).allSatisfy { marker.contains("\"tabIndex\":\($0)") }
        verdict.require(named, "the relaunch marker names the three tabs", seen: marker.isEmpty ? "none seen" : marker)
        driver.relaunch.writeEvidence("sp-marker.json", text: marker)
    }

    /// Kite's update question (Update Now) and quit question (Terminate), when shown.
    @MainActor
    private func answerQuestions(_ driver: SparkleInstallDriver) async throws {
        guard driver.context.copyIsAlive else { return }
        let answer: String? = if driver.relaunch.updateQuestionTexts() != nil {
            UpdateRelaunchLabels.now
        } else if driver.relaunch.workspace.terminateButton != nil {
            V1Labels.terminate
        } else {
            nil
        }
        if let answer {
            driver.context.log("question shown: \(answer)")
            do {
                _ = try await driver.context.gate.pressWindowButtonThroughHook(answer)
            } catch {
                // The copy may quit while the answer is on its way (Sparkle's install goes on): logged, the wait goes
                // on.
                driver.context.log("answer \(answer): \(error.localizedDescription)")
            }
        }
        try await Waiter.pause(Timing.updateQuestionAnswerGap)
    }

    @MainActor
    private func afterInstall(
        _ driver: SparkleInstallDriver, next: String, from build: String, _ verdict: inout TerminalVerdict
    ) async throws {
        let context = driver.context
        let oldPID = context.pid
        let relaunched = try await driver.waitForRelaunchedCopy(after: oldPID)
        verdict.require(
            relaunched != nil,
            "Sparkle relaunches the copy",
            seen: relaunched.map { "pid \($0)" } ?? "none"
        )
        guard let relaunched else { return }
        try context.adopt(pid: relaunched)
        let shell = ProcessEnvironmentReader.value(SparkleLocalFeed.shellVariable, pid: relaunched)
        verdict.require(
            shell == driver.relaunch.fixture.shellWrapper.path,
            "Sparkle's relaunch runs the copy with the fixture shell",
            seen: shell ?? "unreadable"
        )
        try await requireScreen(driver, &verdict)
        let installed = try await driver.relaunch.build()
        verdict.require(installed == next, "the copy is the installed build", seen: "\(installed) (was \(build))")
        try await driver.relaunch.t43.terminal.waitUntilShown(
            FixtureContents.inSyncRepo,
            what: "after Sparkle's relaunch"
        )
        try await requireResumed(driver, &verdict)
        let tree = try await driver.relaunch.workspace.processTree().descendants(of: context.pid)
        driver.relaunch.writeEvidence(
            "sp-processes-after-install.txt",
            text: tree.map(\.arguments).joined(separator: "\n")
        )
        await driver.relaunch.t43.terminal.captureProjectWindow()
    }

    /// After the relaunch each tab resumes its own session, the tabs are back and the relaunch marker is gone.
    @MainActor
    private func requireResumed(_ driver: SparkleInstallDriver, _ verdict: inout TerminalVerdict) async throws {
        var resumed: [String] = []
        _ = try await Waiter.until(timeout: Timing.updateRelaunchResumeWait) {
            resumed = try await driver.relaunch.resumedSessionIDs()
            return resumed.count >= Self.sessions.count
        }
        verdict.require(
            resumed == Self.sessions.map(\.id), "each tab resumes its own session by id, in tab order (no input)",
            seen: resumed.isEmpty ? "no resumed stub" : resumed.joined(separator: ", ")
        )
        let pills = driver.relaunch.workspace.frontWindow.map { driver.relaunch.t43.terminal.pills(in: $0).count } ?? 0
        verdict.require(pills == Self.sessions.count, "the three tabs are in the panel again", seen: "\(pills) pills")
        let marker = try await driver.relaunch.pref(UpdateRelaunchLabels.markerKey)
        let gone = marker == nil || marker == Self.storedNil // The store writes a removed value as JSON null.
        verdict.require(gone, "the marker is gone after the relaunch", seen: marker ?? "no value")
    }

    /// The relaunched copy has no `-KiteLiveCheckScreen`: its windows must still be on the harness's screen (its
    /// `LSEnvironment` display, `LiveCheckScreenPolicy`).
    @MainActor
    private func requireScreen(_ driver: SparkleInstallDriver, _ verdict: inout TerminalVerdict) async throws {
        guard let wanted = ProcessEnvironmentReader.value(SparkleLocalFeed.displayVariable, pid: driver.context.pid)
        else {
            verdict.note("one screen: no display to keep the relaunched copy on")
            return
        }
        var seen = "no window"
        let placed = try await Waiter.until(timeout: Timing.sparkleWindowWait) {
            let frames = driver.relaunch.workspace.app.windows.compactMap(TerminalAX.frame(of:))
            let screens = frames.compactMap { ScreenReader.screen(holding: $0)?.screen.displayID }
            seen = screens.map(String.init).joined(separator: ", ")
            return !screens.isEmpty && screens.allSatisfy { String($0) == wanted }
        }
        verdict.require(placed, "Sparkle's relaunch shows the copy on display \(wanted) only", seen: "displays \(seen)")
    }

    /// Ends the stubs, quits the (hookless) relaunched copy, takes the feed out, then launches the copy with its hook
    /// to close the project and forget its tabs, and once more without the fixture shell.
    @MainActor
    private func cleanup(_ driver: SparkleInstallDriver, originalBuild: String?) async {
        let relaunch = driver.relaunch
        await relaunch.stubs.quitAll(
            [(.claude, UpdateRelaunchDriver.resumedStubName)] + Self.sessions.map { (.claude, $0.name) }
        )
        await relaunch.t43.terminal.logging("quit, restore the copy and close the project") {
            if driver.context.copyIsAlive {
                try await driver.context.quitCopy()
            }
            await driver.restoreCopy(build: originalBuild)
            await relaunch.t43.deletePref(UpdateRelaunchLabels.markerKey)
            try await relaunch.relaunchWithFixtureShell()
        }
        await relaunch.t43.finishClean()
        await relaunch.t43.terminal.logging("relaunch without the fixture shell") {
            try await driver.context.relaunch()
        }
    }
}

/// Sparkle's English button titles (its standard user interface; the copy runs in English).
enum SparkleLabels {
    static let installUpdate = "Install Update"
    static let installAndRelaunch = "Install and Relaunch"
}
