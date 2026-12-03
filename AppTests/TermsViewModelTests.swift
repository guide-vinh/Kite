import AppKit
import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// TERMS: the Terms & Conditions asked at launch. The version compare, Accept storing the current version (a bump asks
/// once more), Quit Kite quitting without storing, the test seam (not required under tests; pre-accepted through the
/// settings the live-check harness passes as launch arguments), and the gates: launch restore waits, project opens and
/// the coordinator's introduction are held until the terms are accepted.
@MainActor
struct TermsViewModelTests {
    private final class QuitRecorder {
        var count = 0
    }

    private func makeTerms(
        store: FakeSettingsStore, current: Int = 1, isRequired: Bool = true, quit: QuitRecorder = QuitRecorder()
    ) -> TermsViewModel {
        TermsViewModel(.init(store: store, currentVersion: current, isRequired: isRequired, quit: { quit.count += 1 }))
    }

    @Test(arguments: [(0, 1, true), (1, 1, false), (2, 1, false), (1, 2, true), (0, 0, false)])
    func aLowerAcceptedVersionNeedsAcceptance(accepted: Int, current: Int, needs: Bool) {
        #expect(TermsVersion.needsAcceptance(accepted: accepted, current: current) == needs)
    }

    @Test func theShippedVersionIsAskedOnAFreshInstall() {
        #expect(TermsVersion.current >= 1)
        #expect(AppSettings.acceptedTermsVersion.defaultValue == 0)
        #expect(TermsVersion.needsAcceptance(accepted: AppSettings.acceptedTermsVersion.defaultValue))
    }

    @Test func acceptStoresTheCurrentVersionAndIsNotAskedAgain() {
        let store = FakeSettingsStore()
        let terms = makeTerms(store: store, current: 3)
        #expect(terms.needsAcceptance)
        #expect(!terms.isAccepted)
        terms.accept()
        #expect(!terms.needsAcceptance)
        #expect(store.value(for: AppSettings.acceptedTermsVersion) == 3)
        #expect(!makeTerms(store: store, current: 3).needsAcceptance)
    }

    @Test func aBumpedVersionAsksOnceMore() {
        let store = FakeSettingsStore()
        store.set(1, for: AppSettings.acceptedTermsVersion)
        #expect(!makeTerms(store: store, current: 1).needsAcceptance)
        let bumped = makeTerms(store: store, current: 2)
        #expect(bumped.needsAcceptance)
        bumped.accept()
        #expect(!makeTerms(store: store, current: 2).needsAcceptance)
    }

    @Test func quitQuitsAndStoresNothing() {
        let store = FakeSettingsStore()
        let recorder = QuitRecorder()
        let terms = makeTerms(store: store, quit: recorder)
        terms.quit()
        #expect(recorder.count == 1)
        #expect(terms.needsAcceptance)
        #expect(!store.hasValue(for: AppSettings.acceptedTermsVersion))
    }

    @Test func notRequiredCountsAsAcceptedAndWritesNothing() async {
        let store = FakeSettingsStore()
        let terms = makeTerms(store: store, isRequired: false)
        #expect(terms.isAccepted)
        await terms.waitUntilAccepted() // Returns at once.
        terms.accept()
        #expect(!store.hasValue(for: AppSettings.acceptedTermsVersion))
    }

    @Test func theHostedAppUnderTestNeverAsks() {
        let environment = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        )
        #expect(environment.terms.isAccepted)
        #expect(environment.projectWindowRouter.isOpenAllowed())
    }

    /// The live-check harness pre-accepts with `-terms.acceptedVersion <JSON data>` in the argument domain; the real
    /// store reads the same data from `UserDefaults`.
    @Test func aPreAcceptedVersionInTheDefaultsSkipsTheDialog() throws {
        let suite = "kite.tests.terms.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data("1000000".utf8), forKey: AppSettings.acceptedTermsVersion.name)
        let logger = LoggerFactory(subsystem: "kite.tests").logger(for: .app)
        let store = UserDefaultsSettingsStore(defaults: defaults, logger: logger)
        let terms = TermsViewModel(.init(store: store, quit: {}))
        #expect(terms.isAccepted)
    }

    @Test func waitingEndsOnAccept() async {
        let terms = makeTerms(store: FakeSettingsStore())
        let waiter = Task { @MainActor in
            await terms.waitUntilAccepted()
            return terms.isAccepted
        }
        await Task.yield()
        terms.accept()
        #expect(await waiter.value)
    }

    @Test func waitingEndsWhenTheTaskIsCancelled() async {
        let terms = makeTerms(store: FakeSettingsStore())
        let waiter = Task { @MainActor in
            await terms.waitUntilAccepted()
            return terms.isAccepted
        }
        await Task.yield()
        waiter.cancel()
        #expect(await waiter.value == false)
        #expect(terms.needsAcceptance)
    }

    @Test func projectOpensAreHeldUntilAccepted() throws {
        let store = FakeSettingsStore()
        let terms = makeTerms(store: store)
        let windows = ProjectWindowsModel(store: store, logger: WorkspaceFixture.logger, loadRestorable: { [] })
        let router = ProjectWindowRouter(windows: windows, settings: store) { _ in }
        router.isOpenAllowed = { terms.isAccepted }
        var opened: [ProjectWindowID] = []
        router.windowOpener = { opened.append($0) }
        let project = URL(filePath: "/tmp/terms-project", directoryHint: .isDirectory)
        router.placeFromSystem(project)
        #expect(windows.window(containing: project) == nil)
        #expect(opened.isEmpty)
        terms.accept()
        router.placeFromSystem(project)
        #expect(windows.window(containing: project) != nil)
        #expect(opened.count == 1)
    }

    @Test func theCoordinatorIntroductionWaitsForTheTerms() async {
        let store = FakeSettingsStore()
        let terms = makeTerms(store: store)
        var launches = 0
        let intro = CoordinatorIntroViewModel(.init(
            store: store,
            launch: { _, _, _ in
                launches += 1
                return true
            },
            plannedHub: { _ in nil },
            chooseFolder: { nil },
            currentProject: { nil },
            tileState: { .none },
            isAllowed: { terms.isAccepted }
        ))
        #expect(await intro.trigger(presenter: nil, errors: nil, from: nil) == nil)
        #expect(intro.request == nil)
        terms.accept()
        #expect(await intro.trigger(presenter: nil, errors: nil, from: nil) == .welcome)
        #expect(launches == 0)
    }

    @Test func termsAndConditionsFollowCheckForUpdatesInTheAppMenu() async throws {
        let title = String(localized: "menu.app.terms")
        let matching = try await MainMenuProbe.allItems().filter { $0.title == title }
        try #require(matching.count == 1, "\(title): \(matching.count) items")
        let item = try #require(matching.first)
        let appMenu = try #require(NSApp.mainMenu?.items.first?.submenu)
        #expect(item.menu === appMenu)
        let titles = appMenu.items.map(\.title)
        #expect(appMenu.index(of: item) == 2, "\(titles)") // About Kite, Check for Updates…, Terms & Conditions….
        #expect(item.isEnabled, "the hosted app runs under tests: the terms count as accepted")
        #expect(item.keyEquivalent.isEmpty, "no default shortcut")
        let windowMenuTitles = NSApp.mainMenu?.items.compactMap(\.submenu).flatMap(\.items).map(\.title) ?? []
        #expect(windowMenuTitles.filter { $0 == TermsText.title() }.isEmpty, "not listed in the Window menu")
    }
}
