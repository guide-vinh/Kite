import Foundation
import LiveCheckCore

/// UW.wait (UPDATEWAIT): an idle claude stub in one tab and a long `sleep` in another. The update relaunch through the
/// hook is held and asks about 1 terminal (the idle agent is not counted); Later keeps the copy and the sleep running;
/// asked again, Update When They Finish keeps waiting while the sleep runs, and once ⌃C ends it the copy quits on its
/// own (the relaunch went on).
struct UpdateWaitCheck: Check {
    let id = "UW.wait"
    private static let stubName = "uwidle"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = UpdateRelaunchDriver(context: context)
        return try await driver.t43.terminal.session(cleanup: {
            await driver.stubs.quitAll([(.claude, Self.stubName)])
            await driver.t43.finishClean()
            await driver.t43.terminal.logging("relaunch without the fixture shell") {
                try await driver.context.relaunch()
                await driver.t43.finishClean() // The relaunch reopens the project; close it again.
            }
        }, { verdict in
            try await driver.relaunchWithFixtureShell()
            try await driver.t43.terminal.openKite([FixtureContents.inSyncRepo])
            try await driver.stubs.start(.claude, name: Self.stubName)
            _ = try await driver.t43.terminal.newTab()
            try await driver.t43.terminal.type(TerminalDriver.sleepCommand)
            let sleeping = try await driver.t43.terminal.waitForSleep(true)
            verdict.require(sleeping, "sleep runs in the second tab", seen: sleeping ? "runs" : "not seen")
            guard sleeping else { return }
            try await later(driver, &verdict)
            try await whenTheyFinish(driver, &verdict)
        })
    }

    @MainActor
    private func ask(_ driver: UpdateRelaunchDriver, _ verdict: inout TerminalVerdict, _ round: String) async throws
        -> Bool
    {
        let reply = try await driver.sendUpdateRelaunch()
        verdict.require(
            reply.detail == UpdateRelaunchLabels.heldReply, "\(round): the app holds the relaunch", seen: reply.detail
        )
        var texts: [String] = []
        let shown = try await Waiter.until(timeout: Timing.updateQuestionWait) {
            texts = driver.updateQuestionTexts() ?? []
            return !texts.isEmpty
        }
        let titled = texts.contains { $0.contains(UpdateRelaunchLabels.oneTerminalTitle) }
        verdict.require(
            shown && titled, "\(round): the window asks \"\(UpdateRelaunchLabels.oneTerminalTitle)\" (the idle agent "
                + "is not counted)", seen: texts.joined(separator: " | ")
        )
        driver.writeEvidence("uw-question-\(round).txt", text: texts.joined(separator: "\n"))
        return shown
    }

    @MainActor
    private func later(_ driver: UpdateRelaunchDriver, _ verdict: inout TerminalVerdict) async throws {
        guard try await ask(driver, &verdict, "first") else { return }
        await driver.t43.terminal.captureProjectWindow()
        try await driver.answerUpdateQuestion(KeyStroke(.escape))
        try await Waiter.pause(Timing.updateWaitPollMargin)
        let alive = driver.context.copyIsAlive
        let sleeping = try await driver.t43.terminal.sleepRuns()
        verdict.require(
            alive && sleeping && driver.updateQuestionTexts() == nil,
            "Later: the question closes, the copy and the sleep keep running",
            seen: "copy \(alive ? "runs" : "gone"), sleep \(sleeping ? "runs" : "gone")"
        )
    }

    @MainActor
    private func whenTheyFinish(_ driver: UpdateRelaunchDriver, _ verdict: inout TerminalVerdict) async throws {
        guard try await ask(driver, &verdict, "second") else { return }
        try await driver.answerUpdateQuestion(KeyStroke(.returnKey))
        try await Waiter.pause(Timing.updateWaitPollMargin)
        let waiting = driver.context.copyIsAlive
        verdict.require(waiting, "Update When They Finish: the copy waits while sleep runs", seen: "\(waiting)")
        try await driver.t43.terminal.interrupt()
        let quit = try await driver.waitForQuit(timeout: Timing.updateRelaunchQuitWait)
        verdict.require(quit, "after ⌃C ends sleep, the copy quits for the relaunch on its own", seen: "\(quit)")
    }
}
