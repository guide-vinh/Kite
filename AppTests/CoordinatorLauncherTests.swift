import Foundation
@testable import Kite
import os
import Testing

/// Step 52, `CoordinatorLauncher` over fakes with a stored hub: validation, the template written without asking (S53),
/// where the project goes, and the coordinator tab started at once or when the workspace is made. The default hub
/// (nothing stored, gone, a project) is `CoordinatorDefaultHubTests`, on disk.
@MainActor
struct CoordinatorLauncherTests {
    private static let hub = URL(filePath: "/work/Hub", directoryHint: .isDirectory)
    private static let other = URL(filePath: "/work/Kite", directoryHint: .isDirectory)

    private final class Recorder {
        var placed: [URL] = []
        var started: [(hub: URL, line: String)] = []
        var workspaces: Set<URL> = []
        var openProjects: [URL] = []
        var notices: [CoordinatorHubNotice] = []
    }

    private let settings = FakeSettingsStore()
    private let opener = FakeProjectFolderOpener()
    private let inspector = FakeCoordinatorHubFolderInspector()
    private let recorder = Recorder()

    private func launcher(templates: FakeHubTemplateWriter = FakeHubTemplateWriter()) -> CoordinatorLauncher {
        let recorder = recorder
        return CoordinatorLauncher(.init(
            store: settings,
            inspector: inspector,
            // Never reached here: every test stores a hub. `nil` Documents would report `.noDefaultFolder`.
            defaultHub: CoordinatorDefaultHubLocator(documents: { nil }, inspector: inspector),
            opener: opener,
            templates: templates,
            placeFromSystem: { recorder.placed.append($0) },
            startSession: { hub, line in
                guard recorder.workspaces.contains(hub) else {
                    return false
                }
                recorder.started.append((hub, line))
                return true
            },
            showNotice: { _, notice in recorder.notices.append(notice) },
            openProjectURLs: { recorder.openProjects },
            logger: Logger(subsystem: "kite.tests", category: "CoordinatorLauncherTests")
        ))
    }

    private func storeHub() {
        settings.set(Self.hub.path(percentEncoded: false), for: AppSettings.aiCoordinatorFolder)
    }

    @Test func aStoredHubIsPlacedAndStartedWithTheOtherProjects() async {
        storeHub()
        recorder.workspaces = [Self.hub]
        recorder.openProjects = [Self.other, Self.hub]
        await launcher().launch(presenter: nil, errors: nil)
        #expect(recorder.placed == [Self.hub])
        #expect(recorder.started.map(\.line) == ["claude --name agent-tong --add-dir /work/Kite"])
        #expect(recorder.notices.isEmpty)
    }

    @Test func aStoredFolderGoesThroughThePresenter() async {
        storeHub()
        recorder.workspaces = [Self.hub]
        let presenter = FakeProjectPresenter()
        await launcher().launch(presenter: presenter, errors: nil)
        #expect(presenter.presented == [Self.hub])
        #expect(recorder.placed.isEmpty, "with a presenter nothing is placed from the system")
        #expect(recorder.started.count == 1)
    }

    /// A stored hub that does not open is reported and kept, so the next launch tries it again.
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
        #expect(recorder.placed == [Self.hub])
    }

    /// S53: a hub without `CLAUDE.md` (or a folder chosen in Settings that is not a project) is set up, no question.
    @Test func aFolderWithoutInstructionsIsSetUpWithoutAsking() async {
        storeHub()
        recorder.workspaces = [Self.hub]
        let templates = FakeHubTemplateWriter(needsSetup: true)
        await launcher(templates: templates).launch(presenter: nil, errors: nil)
        #expect(await templates.writes == [Self.hub])
        #expect(recorder.placed == [Self.hub])
    }

    @Test func aSetUpFolderIsNotWrittenTo() async {
        storeHub()
        let templates = FakeHubTemplateWriter()
        await launcher(templates: templates).launch(presenter: nil, errors: nil)
        #expect(await templates.writes.isEmpty)
    }

    @Test func aFailedSetupIsReportedInTheWelcomeBanner() async {
        storeHub()
        let failure = HubTemplateError.writeFailed(path: "/work/Hub/CLAUDE.md")
        await launcher(templates: FakeHubTemplateWriter(needsSetup: true, failure: failure))
            .launch(presenter: nil, errors: nil)
        #expect(opener.welcomeErrors == [.hubTemplate(failure)])
        #expect(recorder.placed.isEmpty)
    }

    @Test func noDocumentsFolderIsReportedAndNothingIsStored() async {
        let errors = WorkspaceErrorReporter()
        await launcher().launch(presenter: nil, errors: errors)
        #expect(errors.message == HubTemplateError.noDefaultFolder.errorDescription)
        #expect(opener.opened.isEmpty)
        #expect(settings.value(for: AppSettings.aiCoordinatorFolder).isEmpty)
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
}
