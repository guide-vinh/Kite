import CoreKit
import Foundation
@testable import Kite
import Observation
import os
import Testing

/// UX1-16: a poll round that finds the same terminal activity changes nothing observable, so no window's rail (or a
/// shown hint panel) is invalidated every 2 s; a round with a real change is still observed.
@MainActor
struct ProjectRailPollObservationTests {
    private static let kite = URL(filePath: "/projects/kite", directoryHint: .isDirectory)
    private static let web = URL(filePath: "/projects/maple-web", directoryHint: .isDirectory)

    private let source = FakeProjectRailSource([kite, web])
    private let sleeper = FakeSleeper()

    private func makeViewModel() -> ProjectRailViewModel {
        let sleeper = sleeper
        return ProjectRailViewModel(
            source: source, switcher: FakeProjectWindowSwitcher(), revealer: FakeFileRevealer(),
            pasteboard: FakePasteboardWriter(), opener: FakeProjectOpener(), settings: FakeSettingsStore(),
            announcer: FakeProjectRailAnnouncer(),
            logger: Logger(subsystem: "kite.tests", category: "ProjectRailPollObservationTests"),
            sleep: { try await sleeper.sleep($0) }
        )
    }

    /// Ends the current sleep and waits for round `round`.
    private func nextRound(_ viewModel: ProjectRailViewModel, round: Int) async {
        #expect(await Poll.until { await sleeper.pendingCount == 1 })
        await sleeper.advance()
        #expect(await Poll.until { viewModel.poller?.roundCount == round })
    }

    private func observeActivities(of viewModel: ProjectRailViewModel) -> RailObservationFlag {
        let flag = RailObservationFlag()
        withObservationTracking {
            _ = viewModel.terminalActivities
            _ = viewModel.items
        } onChange: {
            flag.set()
        }
        return flag
    }

    /// Failed before UX1-16: every round assigned the dictionary, and `@Observable` reports any assignment.
    @Test func anUnchangedRoundIsNotObserved() async {
        source.activities = [Self.kite: [.running(processNames: ["claude"])], Self.web: [.idle]]
        let viewModel = makeViewModel()
        viewModel.startPolling()
        #expect(await Poll.until { viewModel.poller?.roundCount == 1 })
        let flag = observeActivities(of: viewModel)
        await nextRound(viewModel, round: 2)
        await nextRound(viewModel, round: 3)
        #expect(!flag.isSet, "the same activity twice: no observation change")
        viewModel.poller?.stop()
    }

    @Test func aChangedRoundIsObserved() async {
        source.activities = [Self.kite: [.idle], Self.web: [.idle]]
        let viewModel = makeViewModel()
        viewModel.startPolling()
        #expect(await Poll.until { viewModel.poller?.roundCount == 1 })
        let flag = observeActivities(of: viewModel)
        source.activities[Self.web] = [.running(processNames: ["node"])]
        await nextRound(viewModel, round: 2)
        #expect(flag.isSet)
        #expect(viewModel.items[1].isTerminalRunning)
        viewModel.poller?.stop()
    }

    /// Closing the last window clears the badges; a rail that had none is not invalidated by it.
    @Test func clearingAnEmptyValueIsNotObserved() {
        source.openProjectURLs = []
        let viewModel = makeViewModel()
        let flag = observeActivities(of: viewModel)
        viewModel.projectsDidChange()
        #expect(!flag.isSet)
    }
}

/// Set once by an observation's `onChange`, which may run off the main actor.
private final class RailObservationFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false

    var isSet: Bool {
        lock.withLock { value }
    }

    func set() {
        lock.withLock { value = true }
    }
}
