import ApplicationServices
import Foundation
import LiveCheckCore

/// AUDITBASIC: shared helpers of the `AB.*` checks (basic everyday features, background mode). Files and repositories
/// are written only under the agent's fixture folder; git runs with `GitFixtures.environment` (no user config).
@MainActor
struct AuditBasicSupport {
    let context: CheckContext

    var driver: EditorDriver {
        EditorDriver(context: context)
    }

    /// Writes `text` to `relativePath` under the fixtures (folders made as needed).
    func write(_ text: String, to relativePath: String) throws {
        let url = context.fixture(relativePath)
        guard FixturePathPolicy.isFixture(url, paths: context.paths) else {
            throw EditorCheckError.notAFixture(url.path)
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url, options: .atomic)
    }

    func remove(_ relativePath: String) {
        let url = context.fixture(relativePath)
        guard FixturePathPolicy.isFixture(url, paths: context.paths) else { return }
        // try?: a file that is already gone is the wanted state.
        try? FileManager.default.removeItem(at: url)
    }

    func read(_ relativePath: String) -> String? {
        // try?: a missing file reads as nil, which the caller reports.
        try? String(contentsOf: context.fixture(relativePath), encoding: .utf8)
    }

    /// `git <arguments>` in the fixture repository `repo`; the output, or "error: …".
    @discardableResult
    func git(_ repo: String, _ arguments: [String]) async throws -> String {
        let folder = context.fixture(repo)
        let result = try await context.tools.shell.run(
            context.tools.tool("git"), ["-C", folder.path] + arguments, extraEnvironment: GitFixtures.environment
        )
        return result.succeeded ? result.output : "error: \(result.output)"
    }

    /// A fresh repository `name` with one commit of `files` (path → text), author set locally.
    func makeRepo(_ name: String, files: [String: String], commit: Bool = true) async throws {
        remove(name)
        try FileManager.default.createDirectory(at: context.fixture(name), withIntermediateDirectories: true)
        try await git(name, ["init", "-q", "-b", FixtureContents.branch])
        try await git(name, ["config", "user.name", FixtureContents.authorName])
        try await git(name, ["config", "user.email", FixtureContents.authorEmail])
        for (path, text) in files {
            try write(text, to: "\(name)/\(path)")
        }
        if commit {
            try await git(name, ["add", "-A"])
            try await git(name, ["commit", "-q", "-m", "Initial"])
        }
    }

    /// Every title, label and value under `window` except the editor's and terminal's text areas (long texts cut).
    func texts(in window: AXElement?) -> [String] {
        guard let window else { return [] }
        var result: [String] = []
        for element in EditorAX.all(under: window, { $0.role != kAXTextAreaRole }) {
            let parts: [String?] = [element.title, element.label, element.help, element.valueText]
            for text in parts.compactMap(\.self) where !text.isEmpty {
                result.append(text.count > 160 ? String(text.prefix(160)) + "…" : text)
            }
        }
        return result
    }

    /// Writes the window's texts as a readout file and returns its name.
    @discardableResult
    func recordTexts(_ window: AXElement?, _ reason: String) -> String {
        let lines = ["# texts after: \(reason)", "window: \(window?.title ?? "(none)")"] + texts(in: window)
        return L2Evidence(context: context).readout(lines)
    }

    func outline(_ window: AXElement?, _ reason: String) -> String {
        WindowOutline(context: context).record(window, reason: reason)
    }

    /// A screenshot with `what` logged next to its file name.
    func shot(_ what: String) async {
        let shot = await context.screenshot()
        context.log("screenshot \(shot.url?.lastPathComponent ?? "skipped"): \(what)")
    }

    func pause(_ duration: Duration = .milliseconds(600)) async throws {
        try await Waiter.pause(duration)
    }
}
