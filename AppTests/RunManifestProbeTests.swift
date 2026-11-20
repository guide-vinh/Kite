import CoreKit
import Foundation
@testable import Kite
import Testing

/// `RunManifestProbe` (step 47, FR-RUN-10) against a temporary project: which event folders may hold a manifest, and
/// whether a manifest changed since the baseline (added, edited, removed) while other files did not count.
final class RunManifestProbeTests {
    private let project: URL
    private let probe = RunManifestProbe(names: AppEnvironment.runManifestNames)

    init() throws {
        project = FileManager.default.temporaryDirectory
            .appending(path: "kite-run-probe-" + UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(
            at: project.appending(path: "Packages/Core", directoryHint: .isDirectory), withIntermediateDirectories: true
        )
        try write("Makefile", "build:\n")
        try write("README.md", "hello")
        try write("Packages/Core/Package.swift", "// swift-tools-version:6.0")
    }

    deinit {
        // Best-effort cleanup of the test's own temporary folder; a leftover there harms nothing.
        try? FileManager.default.removeItem(at: project)
    }

    private func write(_ path: String, _ text: String) throws {
        try Data(text.utf8).write(to: project.appending(path: path, directoryHint: .notDirectory))
    }

    private func event(_ folders: String...) -> FileChangeEvent {
        let directories = folders.map {
            $0.isEmpty ? project : project.appending(path: $0, directoryHint: .isDirectory)
        }
        return FileChangeEvent(directories: Set(directories), gitMetadataChanged: false, requiresRescan: false)
    }

    @Test func manifestNamesComeFromTheDetector() {
        let names = AppEnvironment.runManifestNames
        #expect(names.rootNames.isSuperset(of: [
            "Makefile", "makefile", "GNUmakefile", "package.json", "Package.swift", "pnpm-lock.yaml", "yarn.lock",
            "bun.lock", "bun.lockb",
        ]))
        #expect(names.nestedName == "Package.swift")
        #expect(names.maxDepth == 2)
    }

    @Test func candidateFoldersAreTheRootAndFoldersDownToTheDepth() {
        let all = event("", "Packages/Core", "a/b/c", ".git", "node_modules")
        let folders = probe.candidateFolders(of: all, root: project)
        #expect(folders == ["", "Packages/Core"])
        let outside = FileChangeEvent(
            directories: [FileManager.default.temporaryDirectory], gitMetadataChanged: false, requiresRescan: false
        )
        #expect(probe.candidateFolders(of: outside, root: project).isEmpty)
    }

    @Test func anEditedNestedManifestIsAChange() async throws {
        let baseline = await probe.baseline(root: project)
        #expect(Set(baseline.keys) == ["Makefile", "Packages/Core/Package.swift"])
        try write("Packages/Core/Package.swift", "// swift-tools-version:6.0\n// edited, longer")
        #expect(await probe.hasChanges(event("Packages/Core"), root: project, baseline: baseline))
    }

    @Test func anAddedAndARemovedManifestAreChanges() async throws {
        let baseline = await probe.baseline(root: project)
        try write("package.json", "{}")
        #expect(await probe.hasChanges(event(""), root: project, baseline: baseline))
        let second = await probe.baseline(root: project)
        try FileManager.default.removeItem(at: project.appending(path: "Packages/Core/Package.swift"))
        #expect(await probe.hasChanges(event("Packages/Core"), root: project, baseline: second))
    }

    @Test func anotherFileInAManifestFolderIsNoChange() async throws {
        let baseline = await probe.baseline(root: project)
        try write("README.md", "hello, a longer text now")
        try write("Packages/Core/Notes.txt", "notes")
        #expect(!(await probe.hasChanges(event("", "Packages/Core"), root: project, baseline: baseline)))
    }

    @Test func aRescanAlwaysMayChangeManifests() async {
        let baseline = await probe.baseline(root: project)
        let rescan = FileChangeEvent(directories: [], gitMetadataChanged: false, requiresRescan: true)
        #expect(await probe.hasChanges(rescan, root: project, baseline: baseline))
    }
}
