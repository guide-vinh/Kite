import Foundation
import LiveCheckCore

/// `fixtures`: recreates `<agent folder>/fixtures/` on every call. Only that folder is ever removed or written.
@MainActor
struct FixtureBuilder {
    let paths: AgentPaths
    let tools: ToolBox
    let console: Console

    func build() async throws {
        let root = paths.fixtures
        guard paths.isInsideAgentFolder(root) else {
            throw HarnessError.safetyRefusal("fixtures folder \(root.path) is outside the agent folder")
        }
        try ProtectedFolderGuard(folders: .current()).require(root, role: "fixtures folder")
        let manager = FileManager.default
        if manager.fileExists(atPath: root.path) {
            try manager.removeItem(at: root)
        }
        try manager.createDirectory(at: root, withIntermediateDirectories: true)
        let git = GitFixtures(tools: tools, fixtures: root)
        try await git.makeRepos()
        try await git.makeProjects()
        try makeEditorSample(in: root)
        try makeFolders(in: root)
        try makeStandIn(in: root)
        try await AgentStubBuilder(paths: paths, tools: tools, console: console).build()
        console.step("fixtures made in \(root.path)")
        for item in try listing(root) {
            console.line("  \(item)")
        }
        for repo in [FixtureContents.inSyncRepo, FixtureContents.aheadRepo] {
            try await console.line("git -C \(repo) status -sb: \(git.shortStatus(repo))")
        }
    }

    private func makeEditorSample(in root: URL) throws {
        let sample = root.appendingPathComponent(FixtureContents.editorSample, isDirectory: true)
        try write(FixtureContents.sampleSwift, sample.appendingPathComponent(FixtureContents.sampleSwiftFile))
        try write(FixtureContents.readme, sample.appendingPathComponent(FixtureContents.readmeFile))
        try write(
            FixtureContents.guide,
            sample.appendingPathComponent(FixtureContents.guideFolder).appendingPathComponent(FixtureContents.guideFile)
        )
        guard let stripes = StripePattern().image() else { throw HarnessError.fixtureFailed("stripes image") }
        try PNGCodec.write(stripes, to: sample.appendingPathComponent(FixtureContents.stripesFile))
    }

    private func makeFolders(in root: URL) throws {
        let later = root.appendingPathComponent(FixtureContents.openLater, isDirectory: true)
        for folder in FixtureContents.openLaterFolders {
            try write(
                FixtureContents.openLaterReadme(folder),
                later.appendingPathComponent(folder).appendingPathComponent(FixtureContents.readmeFile)
            )
        }
        let third = root.appendingPathComponent(FixtureContents.third, isDirectory: true)
        try write(FixtureContents.thirdReadme, third.appendingPathComponent(FixtureContents.readmeFile))
    }

    private func makeStandIn(in root: URL) throws {
        let script = root.appendingPathComponent(FixtureContents.binFolder)
            .appendingPathComponent(FixtureContents.standIn)
        try write(FixtureContents.standInScript, script)
        try FileManager.default.setAttributes(
            [.posixPermissions: FixtureContents.executablePermissions], ofItemAtPath: script.path
        )
    }

    private func write(_ text: String, _ url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    /// Relative paths of the fixture tree, without the repos' `.git` internals.
    private func listing(_ root: URL) throws -> [String] {
        guard let enumerator = FileManager.default.enumerator(atPath: root.path) else { return [] }
        var items: [String] = []
        while let item = enumerator.nextObject() as? String {
            let parts = item.split(separator: "/")
            if parts
                .contains(".git") ||
                (parts.first.map(String.init) == FixtureContents.originRepo && parts.count > 1)
            {
                continue
            }
            items.append(item)
        }
        return items.sorted()
    }
}
