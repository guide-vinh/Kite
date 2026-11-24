import CoreKit
import Foundation
@testable import Kite
import Testing

/// When the Run segment detects the project's tasks (step 47, FR-RUN-05/10): on its first appearance (once), on its
/// refresh button, and after a file event that changed a manifest, debounced; an event that changed no manifest is
/// ignored. A manifest that failed is listed with its message, beside the other manifests' tasks.
@MainActor
final class RunPanelDetectionTests {
    private static let debounce: Duration = .milliseconds(30)
    /// Longer than the debounce plus a check: a detection that was going to run has run.
    private static let settle: Duration = .milliseconds(300)
    private let project: URL

    init() throws {
        project = FileManager.default.temporaryDirectory
            .appending(path: "kite-run-detect-" + UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        try write("Makefile", "build:\n")
        try write("README.md", "hello")
    }

    deinit {
        // Best-effort cleanup of the test's own temporary folder; a leftover there harms nothing.
        try? FileManager.default.removeItem(at: project)
    }

    private func write(_ name: String, _ text: String) throws {
        try Data(text.utf8).write(to: project.appending(path: name, directoryHint: .notDirectory))
    }

    private func panel(_ fixture: RunPanelFixture) -> RunPanelViewModel {
        RunPanelViewModel(
            projectRoot: project, services: fixture.fixture.services.run, terminal: fixture.workspace.terminal,
            logger: WorkspaceFixture.logger, debounce: Self.debounce
        )
    }

    private var rootEvent: FileChangeEvent {
        FileChangeEvent(directories: [project], gitMetadataChanged: false, requiresRescan: false)
    }

    @Test func theFirstAppearanceDetectsOnceAndRefreshDetectsAgain() async {
        let fixture = await RunPanelFixture()
        #expect(await fixture.fixture.taskDetector.calls == 0, "nothing is read before the segment is shown")
        await fixture.detect()
        fixture.run.viewAppeared()
        await fixture.run.detectionTask?.value
        #expect(await fixture.fixture.taskDetector.calls == 1)
        #expect(fixture.run.sections.map(\.group) == [.make, .scripts, .swift])
        await fixture.run.refresh().value
        #expect(await fixture.fixture.taskDetector.calls == 2)
        #expect(await fixture.fixture.taskDetector.roots == [RunPanelFixture.project, RunPanelFixture.project])
    }

    @Test func aChangedManifestDetectsAgainOnceAfterTheDebounce() async throws {
        let fixture = await RunPanelFixture()
        let run = panel(fixture)
        run.viewAppeared()
        await run.detectionTask?.value
        try write("Makefile", "build:\ntest:\n")
        run.handle(rootEvent)
        run.handle(rootEvent)
        await run.manifestCheck?.value
        try await Task.sleep(for: Self.settle)
        #expect(await fixture.fixture.taskDetector.calls == 2, "two events, one detection")
    }

    @Test func anEventThatChangedNoManifestIsIgnored() async throws {
        let fixture = await RunPanelFixture()
        let run = panel(fixture)
        run.viewAppeared()
        await run.detectionTask?.value
        try write("README.md", "hello, a longer text")
        run.handle(rootEvent)
        let deep = project.appending(path: "a/b/c", directoryHint: .isDirectory)
        run.handle(FileChangeEvent(directories: [deep], gitMetadataChanged: false, requiresRescan: false))
        await run.manifestCheck?.value
        try await Task.sleep(for: Self.settle)
        #expect(await fixture.fixture.taskDetector.calls == 1)
    }

    @Test func eventsBeforeTheFirstAppearanceAreIgnored() async throws {
        let fixture = await RunPanelFixture()
        let run = panel(fixture)
        run.handle(FileChangeEvent(directories: [], gitMetadataChanged: false, requiresRescan: true))
        try await Task.sleep(for: Self.settle)
        #expect(await fixture.fixture.taskDetector.calls == 0)
        #expect(run.manifestCheck == nil)
    }

    @Test func aFailedManifestIsListedBesideTheOtherTasks() async {
        let failure = ProjectTaskSourceFailure(
            sourcePath: "package.json", error: .invalidPackageJSON(path: "package.json")
        )
        let fixture = await RunPanelFixture(tasks: [RunPanelFixture.build], failures: [failure])
        await fixture.detect()
        #expect(fixture.run.failures == [failure])
        #expect(fixture.run.sections.map(\.tasks) == [[RunPanelFixture.build]])
        #expect(!fixture.run.isEmpty)
        #expect(failure.error.localizedDescription.contains("package.json"), "a readable message, not a code")
    }

    @Test func noTasksAndNoFailuresIsTheEmptyState() async {
        let fixture = await RunPanelFixture(tasks: [])
        #expect(fixture.run.isLoading, "loading until the first detection answered")
        await fixture.detect()
        #expect(!fixture.run.isLoading)
        #expect(fixture.run.isEmpty)
    }
}
