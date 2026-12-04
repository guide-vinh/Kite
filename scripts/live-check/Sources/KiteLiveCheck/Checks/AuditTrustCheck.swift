import ApplicationServices
import Foundation
import LiveCheckCore

/// AU.trust (audit0110, GITTRUST): a fixture repository with one executable pre-commit hook and one changed file.
/// Stage in Changes asks the trust question; Cancel stages nothing and is not remembered (Stage asks again); Trust and
/// Continue stages; Unstage then asks nothing; a changed hook asks again.
struct AuditTrustCheck: Check {
    let id = "AU.trust"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TerminalDriver(context: context)
        let editor = EditorDriver(context: context)
        let t43 = T43Driver(context: context)
        return try await driver.session(cleanup: {
            do { try await editor.closeProject(Self.project) } catch { context.log("cleanup: \(error)") }
            await t43.deletePref(Self.trustKey)
            t43.removeFixture(Self.project)
        }, { verdict in
            await t43.deletePref(Self.trustKey)
            let repo = try await makeRepo(context)
            _ = try await editor.openProject(Self.project)
            try await editor.showChanges(in: Self.project)
            try await stageCancelled(editor, repo, context, &verdict)
            try await stageTrusted(editor, repo, context, &verdict)
            try await hookChanged(editor, repo, context, &verdict)
        })
    }

    @MainActor
    private func stageCancelled(
        _ editor: EditorDriver, _ repo: URL, _ context: CheckContext, _ verdict: inout TerminalVerdict
    ) async throws {
        let asked = try await pressStageAndWaitForSheet(editor, &verdict, what: "first Stage")
        _ = await context.screenshot()
        guard asked else { return }
        _ = try editor.answer([Self.cancel])
        try await Waiter.pause(Self.settle)
        let staged = try await stagedNames(repo, context)
        verdict.require(staged.isEmpty, "Cancel stages nothing", seen: "staged: \(staged)")
        let again = try await pressStageAndWaitForSheet(editor, &verdict, what: "Stage after Cancel")
        verdict.require(again, "Cancel is not remembered: Stage asks again", seen: "\(again)")
    }

    @MainActor
    private func stageTrusted(
        _ editor: EditorDriver, _ repo: URL, _ context: CheckContext, _ verdict: inout TerminalVerdict
    ) async throws {
        _ = try editor.answer([Self.trust])
        let staged = try await Waiter.until(timeout: Self.wait) { try await !stagedNames(repo, context).isEmpty }
        verdict.require(staged, "Trust and Continue stages the file", seen: "\(try await stagedNames(repo, context))")
        guard let unstage = try button(Self.unstage, editor) else {
            verdict.require(false, "an Unstage button shows for the staged file", seen: "none")
            return
        }
        try perform(Self.unstage, on: unstage, editor)
        try await Waiter.pause(Self.settle)
        let sheet = sheetShown(editor)
        verdict.require(!sheet, "trusted: Unstage asks nothing", seen: sheet ? "the trust sheet" : "no sheet")
        if sheet { _ = try editor.answer([Self.cancel]) }
        let unstaged = try await Waiter.until(timeout: Self.wait) { try await stagedNames(repo, context).isEmpty }
        verdict.require(unstaged, "Unstage unstages without a question", seen: "\(try await stagedNames(repo, context))")
    }

    @MainActor
    private func hookChanged(
        _ editor: EditorDriver, _ repo: URL, _ context: CheckContext, _ verdict: inout TerminalVerdict
    ) async throws {
        try Self.writeHook(in: repo, extra: "echo changed >/dev/null\n")
        let asked = try await pressStageAndWaitForSheet(editor, &verdict, what: "Stage after the hook changed")
        verdict.require(asked, "a changed hook asks again", seen: "\(asked)")
        _ = await context.screenshot()
        if asked { _ = try editor.answer([Self.cancel]) }
    }

    @MainActor
    private func pressStageAndWaitForSheet(
        _ editor: EditorDriver, _ verdict: inout TerminalVerdict, what: String
    ) async throws -> Bool {
        var stage: AXElement?
        _ = try await Waiter.until(timeout: Self.wait) {
            stage = try button(Self.stage, editor)
            return stage != nil
        }
        guard let stage else {
            let outline = WindowOutline(context: editor.context)
                .record(editor.projectWindow(Self.project), reason: "Stage all in Changes")
            verdict.require(false, "\(what): a Stage button shows in Changes", seen: "none; \(outline)")
            return false
        }
        try perform(Self.stage, on: stage, editor)
        let shown = try await Waiter.until(timeout: Self.wait) { sheetShown(editor) }
        let title = sheetTitle(editor) ?? "no sheet"
        verdict.note("\(what): sheet \(shown ? "shown" : "not shown"), title: \(title)")
        return shown
    }

    /// The Changes section header that carries `name` as a named action ("Changes, 1, Stage all").
    @MainActor
    private func button(_ name: String, _ editor: EditorDriver) throws -> AXElement? {
        EditorAX.first(under: try editor.requireWindow(Self.project)) { element in
            element.actionNames.contains { V1ActionName.matches($0, name) }
        }
    }

    @MainActor
    private func perform(_ name: String, on element: AXElement, _ editor: EditorDriver) throws {
        guard let action = element.actionNames.first(where: { V1ActionName.matches($0, name) }) else { return }
        try editor.gate.perform(action, on: element)
    }

    @MainActor
    private func sheetShown(_ editor: EditorDriver) -> Bool {
        guard let window = editor.projectWindow(Self.project) else { return false }
        return EditorAX.named(Self.trust, roles: [kAXButtonRole], under: window) != nil
    }

    @MainActor
    private func sheetTitle(_ editor: EditorDriver) -> String? {
        guard let window = editor.projectWindow(Self.project) else { return nil }
        let texts = EditorAX.all(under: window) { element in
            [element.valueText, element.label, element.title].compactMap(\.self)
                .contains { $0.hasPrefix(Self.titlePrefix) }
        }
        return texts.first.flatMap { [$0.valueText, $0.label, $0.title].compactMap(\.self).first }
    }

    /// `audit-trust`: one commit, an executable pre-commit hook, README.md changed and not staged.
    @MainActor
    private func makeRepo(_ context: CheckContext) async throws -> URL {
        let repo = context.fixture(Self.project)
        try FileManager.default.createDirectory(at: repo, withIntermediateDirectories: true)
        let fixtures = GitFixtures(tools: context.tools, fixtures: repo.deletingLastPathComponent())
        try await fixtures.initRepository(at: repo)
        try await git(["config", "user.name", FixtureContents.authorName], repo, context)
        try await git(["config", "user.email", FixtureContents.authorEmail], repo, context)
        let readme = repo.appendingPathComponent(FixtureContents.notesFile)
        try Data("audit\n".utf8).write(to: readme)
        try await git(["add", FixtureContents.notesFile], repo, context)
        try await git(["commit", "-q", "-m", "audit"], repo, context)
        try Self.writeHook(in: repo, extra: "")
        try Data("audit\nchanged\n".utf8).write(to: readme)
        return repo
    }

    private static func writeHook(in repo: URL, extra: String) throws {
        let hook = repo.appendingPathComponent(".git/hooks/pre-commit")
        try Data("#!/bin/sh\n\(extra)exit 0\n".utf8).write(to: hook)
        try FileManager.default.setAttributes([.posixPermissions: hookMode], ofItemAtPath: hook.path)
    }

    @MainActor
    private func stagedNames(_ repo: URL, _ context: CheckContext) async throws -> String {
        try await git(["diff", "--cached", "--name-only"], repo, context).output
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    @discardableResult
    @MainActor
    private func git(_ arguments: [String], _ repo: URL, _ context: CheckContext) async throws -> ShellResult {
        try await context.tools.shell.checked(
            context.tools.tool("git"), ["-C", repo.path] + arguments, extraEnvironment: GitFixtures.environment
        )
    }

    private static let project = "audit-trust"
    private static let trustKey = "git.trustedRepositories"
    private static let stage = "Stage all" // A named action of the Changes section header.
    private static let unstage = "Unstage all"
    private static let trust = "Trust and Continue"
    private static let cancel = "Cancel"
    private static let titlePrefix = "This repository runs its own code"
    private static let hookMode = 0o755
    private static let wait: Duration = .seconds(8)
    private static let settle: Duration = .seconds(1)
}
