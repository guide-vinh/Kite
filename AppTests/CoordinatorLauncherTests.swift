import Foundation
@testable import Kite
import os
import Testing

/// Step 52, `CoordinatorLauncher` over fakes: the folder (stored or picked), validation, the setup question and the
/// template, where the project goes, and the coordinator tab started at once or when the workspace is made. A project
/// folder (its own CLAUDE.md, no hub marker) is turned down, picked or stored.
@MainActor
struct CoordinatorLauncherTests {
    private static let hub = URL(filePath: "/work/Hub", directoryHint: .isDirectory)
    private static let other = URL(filePath: "/work/Kite", directoryHint: .isDirectory)
    private static let project = URL(filePath: "/work/Messenger", directoryHint: .isDirectory)

    private final class Recorder {
        var placed: [URL] = []
        var started: [(hub: URL, line: String)] = []
        var workspaces: Set<URL> = []
        var openProjects: [URL] = []
    }

    private let settings = FakeSettingsStore()
    private let picker = FakeFolderPicker()
    private let opener = FakeProjectFolderOpener()
    private let confirmer = FakeCoordinatorSetupConfirmer()
    private let rejecter = FakeCoordinatorFolderRejecter()
    private let inspector = FakeCoordinatorHubFolderInspector(states: [Self.project: .projectNotHub])
    private let recorder = Recorder()

    private func launcher(templates: FakeHubTemplateWriter = FakeHubTemplateWriter()) -> CoordinatorLauncher {
        let recorder = recorder
        return CoordinatorLauncher(
            store: settings,
            chooser: CoordinatorFolderChooser(picker: picker, inspector: inspector, rejecter: rejecter),
            opener: opener, confirmer: confirmer, templates: templates,
            placeFromSystem: { recorder.placed.append($0) },
            startSession: { hub, line in
                guard recorder.workspaces.contains(hub) else {
                    return false
                }
                recorder.started.append((hub, line))
                return true
            },
            openProjectURLs: { recorder.openProjects },
            logger: Logger(subsystem: "kite.tests", category: "CoordinatorLauncherTests")
        )
    }

    private func storeHub() {
        settings.set(Self.hub.path(percentEncoded: false), for: AppSettings.aiCoordinatorFolder)
    }

    @Test func noFolderYetAsksForOneAndStoresIt() async {
        picker.result = Self.hub
        recorder.workspaces = [Self.hub]
        recorder.openProjects = [Self.other, Self.hub]
        await launcher().launch(presenter: nil, errors: nil)
        #expect(picker.pickCount == 1)
        #expect(settings.value(for: AppSettings.aiCoordinatorFolder) == Self.hub.path(percentEncoded: false))
        #expect(recorder.placed == [Self.hub])
        #expect(recorder.started.map(\.line) == ["claude --name agent-tong --add-dir /work/Kite"])
    }

    @Test func cancellingThePickerDoesNothing() async {
        await launcher().launch(presenter: nil, errors: nil)
        #expect(picker.pickCount == 1)
        #expect(opener.opened.isEmpty)
        #expect(recorder.placed.isEmpty)
        #expect(settings.value(for: AppSettings.aiCoordinatorFolder).isEmpty)
    }

    @Test func aStoredFolderSkipsThePickerAndGoesThroughThePresenter() async {
        storeHub()
        recorder.workspaces = [Self.hub]
        let presenter = FakeProjectPresenter()
        await launcher().launch(presenter: presenter, errors: nil)
        #expect(picker.pickCount == 0)
        #expect(presenter.presented == [Self.hub])
        #expect(recorder.placed.isEmpty, "with a presenter nothing is placed from the system")
        #expect(recorder.started.count == 1)
    }

    /// HUB-C: a stored folder that does not open (a volume not mounted) is reported and kept, so it works once it is
    /// back; the next launch tries it again instead of asking.
    @Test func aStoredFolderThatDoesNotOpenIsReportedAndKept() async {
        storeHub()
        opener.failure = .notFound(path: Self.hub.path(percentEncoded: false))
        let errors = WorkspaceErrorReporter()
        let launcher = launcher()
        await launcher.launch(presenter: nil, errors: errors)
        #expect(errors.message != nil)
        #expect(recorder.placed.isEmpty)
        #expect(recorder.started.isEmpty)
        #expect(settings.value(for: AppSettings.aiCoordinatorFolder) == Self.hub.path(percentEncoded: false))
        opener.failure = nil
        recorder.workspaces = [Self.hub]
        await launcher.launch(presenter: nil, errors: errors)
        #expect(picker.pickCount == 0)
        #expect(recorder.placed == [Self.hub])
    }

    @Test func aPickedFolderThatDoesNotOpenIsReportedAndNotStored() async {
        picker.result = Self.hub
        opener.failure = .notFound(path: Self.hub.path(percentEncoded: false))
        let errors = WorkspaceErrorReporter()
        await launcher().launch(presenter: nil, errors: errors)
        #expect(errors.message != nil)
        #expect(recorder.placed.isEmpty)
        #expect(settings.value(for: AppSettings.aiCoordinatorFolder).isEmpty)
    }

    @Test func aFolderWithoutInstructionsIsSetUpWhenConfirmed() async {
        storeHub()
        recorder.workspaces = [Self.hub]
        let templates = FakeHubTemplateWriter(needsSetup: true)
        await launcher(templates: templates).launch(presenter: nil, errors: nil)
        #expect(confirmer.asked == [Self.hub])
        #expect(await templates.writes == [Self.hub])
        #expect(recorder.placed == [Self.hub])
    }

    @Test func decliningTheSetupOpensNothingAndStoresNothing() async {
        picker.result = Self.hub
        confirmer.answer = false
        let templates = FakeHubTemplateWriter(needsSetup: true)
        await launcher(templates: templates).launch(presenter: nil, errors: nil)
        #expect(await templates.writes.isEmpty)
        #expect(recorder.placed.isEmpty)
        #expect(settings.value(for: AppSettings.aiCoordinatorFolder).isEmpty)
    }

    @Test func aSetUpFolderIsNotAskedAbout() async {
        storeHub()
        await launcher().launch(presenter: nil, errors: nil)
        #expect(confirmer.asked.isEmpty)
    }

    @Test func aFailedSetupIsReportedInTheWelcomeBanner() async {
        storeHub()
        let failure = HubTemplateError.writeFailed(path: "/work/Hub/CLAUDE.md")
        await launcher(templates: FakeHubTemplateWriter(needsSetup: true, failure: failure))
            .launch(presenter: nil, errors: nil)
        #expect(opener.welcomeErrors == [.hubTemplate(failure)])
        #expect(recorder.placed.isEmpty)
    }

    /// A new window: the tab starts when the registry makes the hub's workspace, once, with the rail as it is then.
    @Test func aPendingCoordinatorStartsWhenItsWorkspaceIsMade() async {
        storeHub()
        let launcher = launcher()
        await launcher.launch(presenter: nil, errors: nil)
        #expect(recorder.started.isEmpty)
        launcher.workspaceCreated(Self.other)
        #expect(recorder.started.isEmpty, "another project's workspace")
        recorder.workspaces = [Self.hub]
        recorder.openProjects = [Self.hub, Self.other]
        launcher.workspaceCreated(Self.hub)
        launcher.workspaceCreated(Self.hub)
        #expect(recorder.started.map(\.line) == ["claude --name agent-tong --add-dir /work/Kite"])
    }

    /// Review 52 #4: only the latest request waits, so an older hub never starts on a later plain open of it.
    @Test func aNewLaunchDropsAnOlderPendingRequest() async {
        storeHub()
        let launcher = launcher()
        await launcher.launch(presenter: nil, errors: nil)
        settings.set(Self.other.path(percentEncoded: false), for: AppSettings.aiCoordinatorFolder)
        await launcher.launch(presenter: nil, errors: nil)
        recorder.workspaces = [Self.hub, Self.other]
        launcher.workspaceCreated(Self.hub)
        #expect(recorder.started.isEmpty)
        launcher.workspaceCreated(Self.other)
        #expect(recorder.started.map(\.hub) == [Self.other])
    }

    /// The PO's case: a project picked on first use is turned down; nothing is written, stored, opened or started.
    @Test func aPickedProjectIsTurnedDownAndNothingHappens() async {
        picker.result = Self.project
        let templates = FakeHubTemplateWriter(needsSetup: true)
        await launcher(templates: templates).launch(presenter: nil, errors: nil)
        #expect(rejecter.rejected == [Self.project])
        #expect(opener.opened.isEmpty)
        #expect(confirmer.asked.isEmpty)
        #expect(await templates.writes.isEmpty)
        #expect(recorder.placed.isEmpty)
        #expect(settings.value(for: AppSettings.aiCoordinatorFolder).isEmpty)
    }

    @Test func chooseAnotherFolderAfterAProjectUsesTheNextPick() async {
        picker.queued = [Self.project, Self.hub]
        rejecter.choosesAnother = true
        recorder.workspaces = [Self.hub]
        await launcher().launch(presenter: nil, errors: nil)
        #expect(picker.pickCount == 2)
        #expect(settings.value(for: AppSettings.aiCoordinatorFolder) == Self.hub.path(percentEncoded: false))
        #expect(recorder.started.map(\.hub) == [Self.hub])
    }

    /// A stored project (a wrong value saved before this check): turned down and forgotten; cancel opens nothing.
    @Test func aStoredProjectIsTurnedDownAndForgotten() async {
        settings.set(Self.project.path(percentEncoded: false), for: AppSettings.aiCoordinatorFolder)
        await launcher().launch(presenter: nil, errors: nil)
        #expect(rejecter.rejected == [Self.project])
        #expect(picker.pickCount == 0)
        #expect(opener.opened.isEmpty)
        #expect(recorder.started.isEmpty)
        #expect(settings.value(for: AppSettings.aiCoordinatorFolder).isEmpty)
    }

    @Test func aStoredProjectCanBeReplacedByChoosingAnotherFolder() async {
        settings.set(Self.project.path(percentEncoded: false), for: AppSettings.aiCoordinatorFolder)
        picker.result = Self.hub
        rejecter.choosesAnother = true
        recorder.workspaces = [Self.hub]
        await launcher().launch(presenter: nil, errors: nil)
        #expect(picker.pickCount == 1)
        #expect(opener.opened == [Self.hub])
        #expect(settings.value(for: AppSettings.aiCoordinatorFolder) == Self.hub.path(percentEncoded: false))
        #expect(recorder.started.map(\.hub) == [Self.hub])
    }
}
