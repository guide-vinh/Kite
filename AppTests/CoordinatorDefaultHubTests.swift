import Foundation
@testable import Kite
import os
import Testing

/// S53, Window → Coordinator without a valid hub folder: no picker, no question; the default hub
/// (`<Documents>/Kite Hub`) is created and set up, or reused, and stored. Real disk (inspector, locator, template
/// writer) in a temporary folder that stands in for Documents; never the real one.
@MainActor
struct CoordinatorDefaultHubTests {
    private final class Recorder {
        var placed: [URL] = []
        var started: [URL] = []
        var notices: [CoordinatorHubNotice] = []
    }

    private let root: URL
    private let documents: URL
    private let template: URL
    private let settings = FakeSettingsStore()
    private let opener = FakeProjectFolderOpener()
    private let recorder = Recorder()
    private let logger = Logger(subsystem: "kite.tests", category: "CoordinatorDefaultHubTests")

    init() throws {
        root = FileManager.default.temporaryDirectory
            .appending(path: "CoordinatorDefaultHubTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        documents = root.appending(path: "Documents", directoryHint: .isDirectory)
        template = root.appending(path: "Template", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: documents, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: template, withIntermediateDirectories: true)
        for file in HubTemplateFile.allCases {
            try Data("template \(file.resourceName)".utf8).write(to: template.appending(path: file.resourceName))
        }
    }

    private func cleanUp() {
        try? FileManager.default.removeItem(at: root) // Best effort: a leftover temp folder fails nothing.
    }

    private func launcher(documents: URL? = nil) -> CoordinatorLauncher {
        let recorder = recorder
        let folder = documents ?? self.documents
        return CoordinatorLauncher(.init(
            store: settings,
            inspector: FileManagerCoordinatorHubFolderInspector(),
            defaultHub: CoordinatorDefaultHubLocator(
                documents: { folder }, inspector: FileManagerCoordinatorHubFolderInspector()
            ),
            opener: opener,
            templates: FileManagerHubTemplateWriter(templateFolder: template, logger: logger),
            placeFromSystem: { recorder.placed.append($0) },
            startSession: { hub, _ in
                recorder.started.append(hub)
                return true
            },
            showNotice: { _, notice in recorder.notices.append(notice) },
            openProjectURLs: { [] },
            logger: logger
        ))
    }

    private func folder(_ name: String) -> URL {
        documents.appending(path: name, directoryHint: .isDirectory)
    }

    private func write(_ text: String, to path: String, in folder: URL) throws {
        let file = folder.appending(path: path, directoryHint: .notDirectory)
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try Data(text.utf8).write(to: file)
    }

    private func text(_ path: String, in folder: URL) throws -> String {
        try String(contentsOf: folder.appending(path: path, directoryHint: .notDirectory), encoding: .utf8)
    }

    /// Every file under `folder` with its bytes.
    private func snapshot(_ folder: URL) throws -> [String: Data] {
        let base = folder.path(percentEncoded: false)
        var files: [String: Data] = [:]
        for path in try FileManager.default.subpathsOfDirectory(atPath: base) {
            if let data = FileManager.default.contents(atPath: base + "/" + path) {
                files[path] = data
            }
        }
        return files
    }

    private var stored: String {
        settings.value(for: AppSettings.aiCoordinatorFolder)
    }

    @Test func nothingStoredCreatesTheDefaultHubSetsItUpStoresAndStartsIt() async throws {
        defer { cleanUp() }
        let hub = folder("Kite Hub")
        await launcher().launch(presenter: nil, errors: nil)
        for file in HubTemplateFile.allCases {
            #expect(try text(file.destinationPath, in: hub) == "template \(file.resourceName)")
        }
        #expect(stored == hub.path(percentEncoded: false))
        #expect(recorder.placed == [hub])
        #expect(recorder.started == [hub])
        #expect(recorder.notices.isEmpty, "nothing was replaced")
    }

    @Test func anExistingDefaultHubIsReusedByteForByte() async throws {
        defer { cleanUp() }
        let hub = folder("Kite Hub")
        await launcher().launch(presenter: nil, errors: nil)
        try write("my notes", to: "ledger.md", in: hub)
        let before = try snapshot(hub)
        settings.set("", for: AppSettings.aiCoordinatorFolder)
        await launcher().launch(presenter: nil, errors: nil)
        #expect(try snapshot(hub) == before)
        #expect(stored == hub.path(percentEncoded: false))
        #expect(!FileManager.default.fileExists(atPath: folder("Kite Hub 2").path(percentEncoded: false)))
    }

    @Test func aProjectNamedKiteHubIsSkippedForKiteHub2() async throws {
        defer { cleanUp() }
        let project = folder("Kite Hub")
        try write("my project", to: "CLAUDE.md", in: project)
        await launcher().launch(presenter: nil, errors: nil)
        #expect(try snapshot(project) == ["CLAUDE.md": Data("my project".utf8)])
        let hub = folder("Kite Hub 2")
        #expect(try text(CoordinatorHubFolderState.markerPath, in: hub) == "template SKILL.md")
        #expect(stored == hub.path(percentEncoded: false))
        #expect(recorder.started == [hub])
    }

    @Test func aStoredFolderThatIsGoneFallsBackToTheDefault() async {
        defer { cleanUp() }
        let gone = root.appending(path: "Gone", directoryHint: .isDirectory)
        settings.set(gone.path(percentEncoded: false), for: AppSettings.aiCoordinatorFolder)
        await launcher().launch(presenter: nil, errors: nil)
        let hub = folder("Kite Hub")
        #expect(stored == hub.path(percentEncoded: false))
        #expect(recorder.started == [hub])
        #expect(!FileManager.default.fileExists(atPath: gone.path(percentEncoded: false)), "nothing made there")
        #expect(recorder.notices.count == 1)
    }

    @Test func aStoredProjectIsLeftUntouchedAndTheDefaultIsUsedWithOneNotice() async throws {
        defer { cleanUp() }
        let project = root.appending(path: "Messenger", directoryHint: .isDirectory)
        try write("project rules", to: "CLAUDE.md", in: project)
        let before = try snapshot(project)
        settings.set(project.path(percentEncoded: false), for: AppSettings.aiCoordinatorFolder)
        let launcher = launcher()
        await launcher.launch(presenter: nil, errors: nil)
        let hub = folder("Kite Hub")
        #expect(try snapshot(project) == before)
        #expect(stored == hub.path(percentEncoded: false))
        #expect(recorder.notices == [
            .storedFolderIsProject(path: project.path(percentEncoded: false), hub: hub.path(percentEncoded: false)),
        ])
        await launcher.launch(presenter: nil, errors: nil)
        #expect(recorder.notices.count == 1, "said once: the default is stored now")
        #expect(recorder.started == [hub, hub])
    }

    @Test func aTemplateFileTheUserEditedIsNotOverwritten() async throws {
        defer { cleanUp() }
        let hub = folder("Kite Hub")
        try write("my coordinator skill", to: CoordinatorHubFolderState.markerPath, in: hub)
        try write("my readme", to: "README.md", in: hub)
        await launcher().launch(presenter: nil, errors: nil)
        #expect(try text(CoordinatorHubFolderState.markerPath, in: hub) == "my coordinator skill")
        #expect(try text("README.md", in: hub) == "my readme")
        #expect(try text("CLAUDE.md", in: hub) == "template CLAUDE.md", "the missing files are written")
        #expect(stored == hub.path(percentEncoded: false))
    }

    /// Documents is a file here, so the folder cannot be made: the error is shown, nothing stored or opened.
    @Test func aFolderThatCannotBeCreatedShowsTheErrorAndStoresNothing() async throws {
        defer { cleanUp() }
        let notAFolder = root.appending(path: "NotAFolder", directoryHint: .notDirectory)
        try Data("file".utf8).write(to: notAFolder)
        let errors = WorkspaceErrorReporter()
        await launcher(documents: notAFolder).launch(presenter: nil, errors: errors)
        let path = notAFolder.appending(path: "Kite Hub", directoryHint: .isDirectory).path(percentEncoded: false)
        #expect(errors.message == HubTemplateError.writeFailed(path: path).errorDescription)
        #expect(stored.isEmpty)
        #expect(opener.opened.isEmpty)
        #expect(recorder.started.isEmpty)
    }

    @Test func theDefaultCandidatesAreNumberedAndBounded() {
        let names = CoordinatorHub.defaultFolderCandidates(in: documents).map(\.lastPathComponent)
        #expect(names.prefix(3) == ["Kite Hub", "Kite Hub 2", "Kite Hub 3"])
        #expect(names.count == Limits.coordinatorDefaultHubFolders)
    }

    // MARK: The introduction (HUBINTRO)

    /// The introduction over this launcher and the real disk; Change… picks `choice`.
    private func intro(_ launcher: CoordinatorLauncher, choice: URL? = nil) -> CoordinatorIntroViewModel {
        CoordinatorIntroViewModel(.init(
            store: settings,
            launch: { await launcher.launch(presenter: $0, errors: $1, folder: $2) },
            plannedHub: { await launcher.plannedHubFolder(choice: $0) },
            chooseFolder: { choice },
            currentProject: { nil },
            tileState: { _ in .none }
        ))
    }

    /// The introduction names the folder Start opens, and Cancel leaves the disk and the settings as they were.
    @Test func theIntroductionNamesTheDefaultHubAndCancelCreatesNothing() async throws {
        defer { cleanUp() }
        try write("my project", to: "CLAUDE.md", in: folder("Kite Hub"))
        let intro = intro(launcher())
        await intro.trigger(presenter: nil, errors: nil, from: nil)
        #expect(intro.request?.folder == folder("Kite Hub 2"))
        intro.cancel()
        #expect(!FileManager.default.fileExists(atPath: folder("Kite Hub 2").path(percentEncoded: false)))
        #expect(try snapshot(documents) == ["Kite Hub/CLAUDE.md": Data("my project".utf8)])
        #expect(!settings.hasValue(for: AppSettings.aiCoordinatorFolder))
        #expect(!settings.hasValue(for: AppSettings.coordinatorIntroduced))
        #expect(recorder.started.isEmpty)
    }

    @Test func startCreatesTheNamedHubAndStartsIt() async {
        defer { cleanUp() }
        let intro = intro(launcher())
        await intro.trigger(presenter: nil, errors: nil, from: nil)
        await intro.start()
        let hub = folder("Kite Hub")
        #expect(recorder.started == [hub])
        #expect(stored == hub.path(percentEncoded: false))
        #expect(settings.value(for: AppSettings.coordinatorIntroduced))
    }

    /// Change…'s folder (an empty one, as Settings' chooser returns it) is the hub: set up, stored and started; the
    /// default hub is never made.
    @Test func aChangedFolderIsTheHub() async throws {
        defer { cleanUp() }
        let chosen = root.appending(path: "My Hub", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: chosen, withIntermediateDirectories: true)
        let intro = intro(launcher(), choice: chosen)
        await intro.trigger(presenter: nil, errors: nil, from: nil)
        await intro.changeFolder()
        #expect(intro.request?.folder == chosen)
        await intro.start()
        #expect(recorder.started == [chosen])
        #expect(stored == chosen.path(percentEncoded: false))
        #expect(try text(CoordinatorHubFolderState.markerPath, in: chosen) == "template SKILL.md")
        #expect(!FileManager.default.fileExists(atPath: folder("Kite Hub").path(percentEncoded: false)))
    }
}
