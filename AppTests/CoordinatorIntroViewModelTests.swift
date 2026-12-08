import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// HUBINTRO, `CoordinatorIntroViewModel` over fakes: the first trigger shows the introduction and starts nothing; Start
/// launches with the folder shown and remembers the introduction once the hub opened; Cancel starts and writes
/// nothing; later triggers launch at once; Change… goes through Settings' chooser (a project is turned down); where the
/// sheet shows; the tile's state.
@MainActor
struct CoordinatorIntroViewModelTests {
    private static let project = URL(filePath: "/work/Kite", directoryHint: .isDirectory)
    private static let hub = URL(filePath: "/Users/sample/Documents/Kite Hub", directoryHint: .isDirectory)
    private static let other = URL(filePath: "/work/Other Hub", directoryHint: .isDirectory)

    private final class Recorder {
        var launches: [URL?] = []
        var launchSucceeds = true
        var planned: [URL?] = []
        var current: URL?
        var tileState = CoordinatorTileState.none
        var tileHubs: [URL] = []
    }

    private let store = FakeSettingsStore()
    private let recorder = Recorder()
    private let picker = FakeFolderPicker()
    private let rejecter = FakeCoordinatorFolderRejecter()

    /// `states`: what Settings' chooser sees of the picked folders (any other: a hub).
    private func intro(states: [URL: CoordinatorHubFolderState] = [:]) -> CoordinatorIntroViewModel {
        let recorder = recorder
        let chooser = CoordinatorFolderChooser(
            picker: picker, inspector: FakeCoordinatorHubFolderInspector(states: states), rejecter: rejecter
        )
        return CoordinatorIntroViewModel(.init(
            store: store,
            launch: { _, _, folder in
                recorder.launches.append(folder)
                return recorder.launchSucceeds
            },
            plannedHub: { choice in
                recorder.planned.append(choice)
                return Self.hub
            },
            chooseFolder: { await chooser.pickFolder() },
            currentProject: { recorder.current },
            tileState: { hub in
                recorder.tileHubs.append(hub)
                return recorder.tileState
            }
        ))
    }

    @Test func theFirstTriggerShowsTheIntroductionAndStartsNothing() async {
        let intro = intro()
        let shown = await intro.trigger(presenter: nil, errors: nil, from: Self.project)
        #expect(shown == .project(Self.project))
        #expect(intro.request?.window == .project(Self.project))
        #expect(intro.request?.displayPath == "/Users/sample/Documents/Kite Hub")
        #expect(intro.request?.isChosen == false)
        #expect(recorder.launches.isEmpty)
        #expect(!store.hasValue(for: AppSettings.coordinatorIntroduced))
    }

    @Test func startLaunchesWithTheStoredFolderAndRemembersTheIntroduction() async {
        let intro = intro()
        await intro.trigger(presenter: nil, errors: nil, from: Self.project)
        await intro.start()
        #expect(recorder.launches == [nil], "no choice: the launch uses the stored folder or the default hub")
        #expect(intro.request == nil)
        #expect(store.value(for: AppSettings.coordinatorIntroduced))
    }

    @Test func aFailedStartShowsTheIntroductionAgainNextTime() async {
        recorder.launchSucceeds = false
        let intro = intro()
        await intro.trigger(presenter: nil, errors: nil, from: Self.project)
        await intro.start()
        #expect(!store.value(for: AppSettings.coordinatorIntroduced))
        await intro.trigger(presenter: nil, errors: nil, from: Self.project)
        #expect(intro.request != nil)
        #expect(recorder.launches.count == 1)
    }

    @Test func cancelStartsAndWritesNothing() async {
        let intro = intro()
        await intro.trigger(presenter: nil, errors: nil, from: Self.project)
        intro.cancel()
        #expect(intro.request == nil)
        #expect(recorder.launches.isEmpty)
        #expect(!store.hasValue(for: AppSettings.coordinatorIntroduced))
        #expect(!store.hasValue(for: AppSettings.aiCoordinatorFolder))
        await intro.start()
        #expect(recorder.launches.isEmpty, "Start after Cancel has nothing to start")
    }

    @Test func aTriggerAfterTheFirstStartLaunchesAtOnce() async {
        store.set(true, for: AppSettings.coordinatorIntroduced)
        let intro = intro()
        let shown = await intro.trigger(presenter: nil, errors: nil, from: Self.project)
        #expect(shown == nil)
        #expect(intro.request == nil)
        #expect(recorder.launches == [nil])
        #expect(recorder.planned.isEmpty, "no introduction: nothing inspected for it")
    }

    @Test func aSecondTriggerWhileShownDoesNothing() async {
        let intro = intro()
        await intro.trigger(presenter: nil, errors: nil, from: Self.project)
        let first = intro.request?.id
        let shown = await intro.trigger(presenter: nil, errors: nil, from: Self.other)
        #expect(shown == nil)
        #expect(intro.request?.id == first)
        #expect(recorder.launches.isEmpty)
    }

    @Test func changeUsesThePickedFolderForStart() async {
        picker.result = Self.other
        let intro = intro()
        await intro.trigger(presenter: nil, errors: nil, from: Self.project)
        await intro.changeFolder()
        #expect(intro.request?.folder == Self.other)
        #expect(intro.request?.isChosen == true)
        #expect(!store.hasValue(for: AppSettings.aiCoordinatorFolder), "kept in the request until Start")
        await intro.start()
        #expect(recorder.launches == [Self.other])
    }

    /// As Settings' Choose…: a project folder is turned down, and cancelling the alert keeps the folder shown.
    @Test func changeTurnsDownAProjectAsSettingsDoes() async {
        let messenger = URL(filePath: "/work/Messenger", directoryHint: .isDirectory)
        picker.result = messenger
        let intro = intro(states: [messenger: .projectNotHub])
        await intro.trigger(presenter: nil, errors: nil, from: Self.project)
        await intro.changeFolder()
        #expect(rejecter.rejected == [messenger])
        #expect(intro.request?.folder == Self.hub)
        #expect(intro.request?.isChosen == false)
    }

    @Test func aCancelledChangeKeepsTheFolder() async {
        let intro = intro()
        await intro.trigger(presenter: nil, errors: nil, from: Self.project)
        await intro.changeFolder()
        #expect(intro.request?.folder == Self.hub)
        #expect(intro.request?.isChosen == false)
    }

    @Test func outsideAProjectWindowTheFrontmostProjectShowsIt() async {
        recorder.current = Self.other
        let intro = intro()
        #expect(await intro.trigger(presenter: nil, errors: nil, from: nil) == .project(Self.other))
    }

    @Test func withoutAProjectWindowTheWelcomeWindowShowsIt() async {
        let intro = intro()
        #expect(await intro.trigger(presenter: nil, errors: nil, from: nil) == .welcome)
    }

    @Test func theTileStateComesFromTheStoredHubFolder() async {
        let intro = intro()
        recorder.tileState = .working(progress: nil)
        await intro.refreshHubFolder()
        #expect(intro.tileState == .none, "no hub folder is stored")
        #expect(recorder.tileHubs.isEmpty)
        store.set("/hubs/first", for: AppSettings.aiCoordinatorFolder)
        await intro.refreshHubFolder()
        #expect(intro.tileState == .working(progress: nil))
        store.set("/hubs/second", for: AppSettings.aiCoordinatorFolder)
        await intro.refreshHubFolder()
        _ = intro.tileState
        #expect(recorder.tileHubs.map { $0.path(percentEncoded: false) } == ["/hubs/first/", "/hubs/second/"])
    }

    @Test func aChangedHubFolderRedrawsTheTile() async {
        let intro = intro()
        let changed = OSAllocatedUnfairLock(initialState: false)
        withObservationTracking { _ = intro.tileState } onChange: { changed.withLock { $0 = true } }
        store.set("/hubs/second", for: AppSettings.aiCoordinatorFolder)
        await intro.refreshHubFolder()
        #expect(changed.withLock { $0 })
    }
}
