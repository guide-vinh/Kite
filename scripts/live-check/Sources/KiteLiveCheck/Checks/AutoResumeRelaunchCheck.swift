import Foundation
import LiveCheckCore

/// AR.relaunch (AUTORESUME): two claude stubs with Claude pid files (ids A, B); the update relaunch through the hook
/// writes the marker, the quit is answered, the build is bumped (an installed update) and the copy launched again; each
/// restored tab then runs `claude --resume <its id>` (the stub, the fixture PATH has no other claude) on its own.
/// RCRESUME: the first stub starts with `--remote-control arhub --add-dir <the fixture repo>`; its resume must carry
/// both again, and the second (started without) must not get Remote Control. RCRESUME2: the third starts without
/// `--remote-control`, but its pid file says Remote Control was turned on inside the session (`bridgeSessionId`, name
/// `arfile`); its resume must carry `--remote-control arfile`.
struct AutoResumeRelaunchCheck: Check {
    let id = "AR.relaunch"
    private static let sessions = [
        (name: "arone", id: "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10"),
        (name: "artwo", id: "5d1e9a7b-2c4f-4e8a-b3d6-9f0a1c2e3b4d"),
        (name: "arthree", id: "9c3a5e7f-1b2d-4f6a-8e0c-2d4b6f8a0c1e"),
    ]

    private static let storedNil = "null"
    /// RCRESUME: the Remote Control name the first stub starts with.
    private static let remoteControlName = "arhub"
    /// RCRESUME2: the session name the third stub's pid file gives with its Remote Control bridge.
    private static let sessionFileName = "arfile"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = UpdateRelaunchDriver(context: context)
        var originalBuild: String?
        return try await driver.t43.terminal.session(cleanup: {
            await cleanup(driver, originalBuild: originalBuild)
        }, { verdict in
            try await driver.relaunchWithFixtureShell()
            try await driver.t43.terminal.openKite([FixtureContents.inSyncRepo])
            let claude = try await driver.resolvedClaude()
            let stubPath = driver.stubs.layout.script(.claude).path
            verdict.require(claude == stubPath, "claude resolves to the stub in the copy's tabs", seen: claude ?? "-")
            guard claude == stubPath else { return } // Never relaunch into a resume that could reach another claude.
            let folder = context.paths.fixtures.appending(path: FixtureContents.inSyncRepo)
            let launch = [UpdateRelaunchFixture.remoteControlOption, Self.remoteControlName,
                          UpdateRelaunchFixture.addDirectoryOption, folder.path]
            try await driver.startStub(
                Self.sessions[0].name, sessionID: Self.sessions[0].id, cwd: folder, extra: launch
            )
            _ = try await driver.t43.terminal.newTab()
            try await driver.startStub(Self.sessions[1].name, sessionID: Self.sessions[1].id, cwd: folder)
            _ = try await driver.t43.terminal.newTab()
            try await driver.startStub(
                Self.sessions[2].name, sessionID: Self.sessions[2].id, cwd: folder,
                remoteControlName: Self.sessionFileName
            )
            try await beforeRelaunch(driver, &verdict)
            try driver.clearResumedStubCue()
            let build = try await driver.build()
            originalBuild = build
            try await relaunch(driver, from: build, &verdict)
            try await afterRelaunch(driver, &verdict)
            try await launchOptionsCameBack(driver, folder: folder.path, &verdict)
        })
    }

    @MainActor
    private func beforeRelaunch(_ driver: UpdateRelaunchDriver, _ verdict: inout TerminalVerdict) async throws {
        let ids = Self.sessions.map(\.id)
        var tabs = ""
        let known = try await Waiter.until(timeout: Timing.updateRelaunchFactsWait) {
            tabs = try await driver.pref(UpdateRelaunchLabels.openTabsKey) ?? ""
            return ids.allSatisfy(tabs.contains) && tabs.contains(Self.remoteControlName)
                && tabs.contains(Self.sessionFileName)
        }
        verdict.require(
            known, "the tabs' record names every session id, the first one's and the third one's Remote Control",
            seen: tabs
        )
        let reply = try await driver.sendUpdateRelaunch()
        verdict.note("hook: \(reply.detail)")
        var marker = ""
        let written = try await Waiter.until(timeout: Timing.updateRelaunchMarkerWait) {
            marker = try await driver.pref(UpdateRelaunchLabels.markerKey) ?? ""
            return Self.sessions.indices.allSatisfy { marker.contains("\"tabIndex\":\($0)") }
        }
        verdict.require(written, "the running copy writes the relaunch marker naming every tab", seen: marker)
        let quit = try await driver.waitForQuit(timeout: Timing.updateRelaunchQuitWait)
        verdict.require(quit, "the copy quits for the relaunch (Terminate answered)", seen: quit ? "quit" : "runs")
        driver.writeEvidence("ar-marker.json", text: marker)
        driver.writeEvidence("ar-open-tabs.json", text: tabs)
    }

    @MainActor
    private func relaunch(
        _ driver: UpdateRelaunchDriver, from build: String, _ verdict: inout TerminalVerdict
    ) async throws {
        guard let next = UpdateRelaunchFixture.nextBuild(after: build) else {
            throw V1CheckError.notFound("a numeric CFBundleVersion in the copy (\(build))")
        }
        try await driver.setBuild(next)
        try await driver.context.relaunch(environment: driver.fixture.launchEnvironment)
        try await driver.t43.terminal.waitUntilShown(FixtureContents.inSyncRepo, what: "after the update relaunch")
        verdict.note("relaunched as build \(next) (was \(build))")
    }

    @MainActor
    private func afterRelaunch(_ driver: UpdateRelaunchDriver, _ verdict: inout TerminalVerdict) async throws {
        var resumed: [String] = []
        _ = try await Waiter.until(timeout: Timing.updateRelaunchResumeWait) {
            resumed = try await driver.resumedSessionIDs()
            return resumed.count >= Self.sessions.count
        }
        let wanted = Self.sessions.map(\.id)
        verdict.require(
            resumed == wanted, "each tab resumes its own session by id, first tab first (no input)",
            seen: resumed.isEmpty ? "no resumed stub" : resumed.joined(separator: ", ")
        )
        let marker = try await driver.pref(UpdateRelaunchLabels.markerKey)
        let gone = marker == nil || marker == Self.storedNil // The store writes a removed value as JSON null.
        verdict.require(gone, "the marker is gone after the relaunch", seen: marker ?? "no value")
        await driver.t43.terminal.captureProjectWindow()
        let tree = try await driver.workspace.processTree().descendants(of: driver.context.pid)
        driver.writeEvidence("ar-processes-after-relaunch.txt", text: tree.map(\.arguments).joined(separator: "\n"))
    }

    /// RCRESUME: the first session's resume carries `--remote-control arhub --add-dir <folder>`; the second gets no
    /// Remote Control; RCRESUME2: the third gets `--remote-control arfile` from its pid file.
    @MainActor
    private func launchOptionsCameBack(
        _ driver: UpdateRelaunchDriver, folder: String, _ verdict: inout TerminalVerdict
    ) async throws {
        let rows = try await driver.resumedRows()
        let first = rows.first { $0.id == Self.sessions[0].id }?.arguments ?? ""
        let second = rows.first { $0.id == Self.sessions[1].id }?.arguments ?? ""
        let third = rows.first { $0.id == Self.sessions[2].id }?.arguments ?? ""
        verdict.require(
            UpdateRelaunchFixture.carriesLaunchOptions(
                first,
                remoteControlName: Self.remoteControlName,
                folder: folder
            ),
            "the first tab's resume carries --remote-control \(Self.remoteControlName) and its --add-dir folder",
            seen: first.isEmpty ? "no resumed stub" : first
        )
        verdict.require(
            !second.isEmpty && !UpdateRelaunchFixture.carriesRemoteControl(second),
            "the second tab's resume has no --remote-control (it was started without)",
            seen: second.isEmpty ? "no resumed stub" : second
        )
        verdict.require(
            UpdateRelaunchFixture.carriesRemoteControl(third, named: Self.sessionFileName),
            "the third tab's resume carries --remote-control \(Self.sessionFileName) from its pid file (RCRESUME2)",
            seen: third.isEmpty ? "no resumed stub" : third
        )
    }

    @MainActor
    private func cleanup(_ driver: UpdateRelaunchDriver, originalBuild: String?) async {
        await driver.stubs.quitAll(
            [(.claude, UpdateRelaunchDriver.resumedStubName)] + Self.sessions.map { (.claude, $0.name) }
        )
        await driver.t43.finishClean()
        await driver.t43.terminal.logging("quit, restore the build and relaunch without the fixture shell") {
            if driver.context.copyIsAlive {
                try await driver.context.quitCopy()
            }
            if let originalBuild {
                try await driver.setBuild(originalBuild)
            }
            try await driver.context.relaunch()
        }
    }
}
