import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// UPDATEWAIT: "Install and Relaunch" on a fake updater, through `UpdatesViewModel` and `UpdateRelaunchGuard`. With no
/// busy terminal the relaunch goes on at once; with one, the question decides: Update When They Finish (relaunch once
/// none is busy), Update Now (relaunch at once), Later (held; no relaunch).
@MainActor
struct UpdateRelaunchGuardTests {
    private static let busyTab = TerminalBusyTab(tabID: UUID(), title: "gate", processNames: ["bash"])

    /// The scripted world: the busy tabs of each probe in order (the last one repeats), the answer, the questions.
    @MainActor
    final class Script {
        var probes: [[TerminalBusyTab]]
        var choice: UpdateWaitChoice
        private(set) var probeCount = 0
        private(set) var questions: [[TerminalBusyTab]] = []
        private(set) var sleeps = 0

        init(probes: [[TerminalBusyTab]], choice: UpdateWaitChoice = .whenTheyFinish) {
            self.probes = probes
            self.choice = choice
        }

        func probe() -> [TerminalBusyTab] {
            defer { probeCount += 1 }
            return probes[min(probeCount, probes.count - 1)]
        }

        func ask(_ busy: [TerminalBusyTab]) -> UpdateWaitChoice {
            questions.append(busy)
            return choice
        }

        func sleep() -> Bool {
            sleeps += 1
            return true
        }
    }

    /// The checker, the guard, and the view model between them (kept by the caller: the checker holds it weakly).
    private func wire(_ script: Script) -> (FakeUpdateChecker, UpdateRelaunchGuard, UpdatesViewModel) {
        let checker = FakeUpdateChecker()
        let updates = UpdatesViewModel(store: FakeSettingsStore(), checker: checker)
        let relaunchGuard = UpdateRelaunchGuard(
            busyTabs: { script.probe() }, ask: { script.ask($0) }, pollInterval: .zero,
            sleep: { _ in script.sleep() },
            logger: Logger(subsystem: "kite.tests", category: "UpdateRelaunchGuardTests")
        )
        updates.shouldPostponeRelaunch = { relaunchGuard.shouldPostponeRelaunch(install: $0) }
        return (checker, relaunchGuard, updates)
    }

    @Test func withNoBusyTerminalTheRelaunchGoesOnWithoutAQuestion() async throws {
        let script = Script(probes: [[]])
        let (checker, relaunchGuard, updates) = wire(script)
        defer { withExtendedLifetime(updates) {} }
        #expect(checker.simulateInstallAndRelaunch(), "the guard always holds, then decides")
        await relaunchGuard.pending?.value
        #expect(checker.relaunchCount == 1)
        #expect(script.questions.isEmpty)
    }

    @Test func updateWhenTheyFinishRelaunchesOnceNoneIsBusy() async throws {
        let script = Script(probes: [[Self.busyTab], [Self.busyTab], [Self.busyTab], []], choice: .whenTheyFinish)
        let (checker, relaunchGuard, updates) = wire(script)
        defer { withExtendedLifetime(updates) {} }
        checker.simulateInstallAndRelaunch()
        await relaunchGuard.pending?.value
        #expect(script.questions == [[Self.busyTab]])
        #expect(checker.relaunchCount == 1)
        #expect(script.probeCount == 4, "probed until the last command finished")
        #expect(script.sleeps == 3)
    }

    @Test func updateNowRelaunchesAtOnce() async throws {
        let script = Script(probes: [[Self.busyTab]], choice: .now)
        let (checker, relaunchGuard, updates) = wire(script)
        defer { withExtendedLifetime(updates) {} }
        checker.simulateInstallAndRelaunch()
        await relaunchGuard.pending?.value
        #expect(script.questions == [[Self.busyTab]])
        #expect(checker.relaunchCount == 1)
        #expect(script.sleeps == 0)
    }

    @Test func laterKeepsTheRelaunchHeld() async throws {
        let script = Script(probes: [[Self.busyTab]], choice: .later)
        let (checker, relaunchGuard, updates) = wire(script)
        defer { withExtendedLifetime(updates) {} }
        checker.simulateInstallAndRelaunch()
        await relaunchGuard.pending?.value
        #expect(script.questions == [[Self.busyTab]])
        #expect(checker.relaunchCount == 0, "Later: no relaunch; the update installs when the app quits")
    }

    @Test func withoutTheGuardTheRelaunchIsNotHeld() {
        let checker = FakeUpdateChecker()
        let updates = UpdatesViewModel(store: FakeSettingsStore(), checker: checker)
        #expect(!checker.simulateInstallAndRelaunch())
        #expect(checker.relaunchCount == 1)
        withExtendedLifetime(updates) {}
    }
}
