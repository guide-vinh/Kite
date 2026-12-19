import ApplicationServices
import Foundation
import LiveCheckCore

/// AB.git (AUDITBASIC, background mode): the Changes panel on fresh repositories. ab-git (modified, deleted,
/// untracked, names with spaces and accents): rows shown, Stage on one row (AXPress) stages it in git, Discard… asks
/// before doing anything, a typed message and Commit make a commit. Then a repository with no commits, a detached
/// HEAD, a merge with a conflict and a folder that is not a repository: each opened, its texts and a screenshot kept.
struct AuditBasicGitCheck: Check {
    let id = "AB.git"
    static let repo = "ab-git"
    static let spaced = "name with space.txt"
    static let accented = "\u{00FC}n\u{00EF}code.txt"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let kit = AuditBasicSupport(context: context)
        try await kit.makeRepo(Self.repo, files: [
            "a.txt": "one\n", "dir/b.txt": "two\n", Self.spaced: "three\n", Self.accented: "four\n",
        ])
        try kit.write("one changed\n", to: "\(Self.repo)/a.txt")
        try kit.write("three changed\n", to: "\(Self.repo)/\(Self.spaced)")
        kit.remove("\(Self.repo)/dir/b.txt")
        try kit.write("new\n", to: "\(Self.repo)/new \u{00E9}.txt")
        var outcome = try await kit.driver.session([Self.repo], restore: {}) { verdict in
            try await changes(kit, &verdict)
        }
        for (repo, setup) in edgeRepos(kit) {
            let name = repo.name
            try await setup()
            let edge = try await kit.driver.session([name], restore: {}) { verdict in
                try await kit.driver.showChanges(in: name, requiringCommitField: repo.isRepository)
                try await kit.pause(.seconds(2))
                let window = kit.driver.projectWindow(name)
                kit.recordTexts(window, "\(name) opened, Changes shown")
                await kit.shot("\(name): branch line and Changes panel")
                let missing = repo.missing(in: kit.texts(in: window))
                verdict.expect(
                    missing.isEmpty,
                    "\(name) shows \(repo.expected.joined(separator: " / "))"
                        + (missing.isEmpty ? "" : " (missing: \(missing.joined(separator: ", ")))")
                )
            }
            context.log("\(name): \(edge.status) \(edge.reason)")
            if edge.isFailure, !outcome.isFailure {
                outcome = edge
            }
        }
        return outcome
    }

    @MainActor
    private func changes(_ kit: AuditBasicSupport, _ verdict: inout EditorVerdict) async throws {
        let driver = kit.driver
        try await driver.showChanges(in: Self.repo)
        try await kit.pause(.seconds(2))
        let window = driver.projectWindow(Self.repo)
        kit.recordTexts(window, "ab-git Changes")
        _ = kit.outline(window, "ab-git Changes")
        await kit.shot("ab-git Changes: 2 modified, 1 deleted, 1 untracked")
        for name in ["a.txt", "b.txt", Self.spaced, "new \u{00E9}.txt"] {
            verdict.expect(Self.row(name, kit) != nil, "Changes lists \(name)")
        }
        try await press("Stage", inRowOf: Self.spaced, kit, &verdict)
        let staged = try await Waiter.until(timeout: .seconds(5)) {
            try await kit.git(Self.repo, ["diff", "--cached", "--name-only"]).contains(Self.spaced)
        }
        verdict.expect(staged, "Stage on \(Self.spaced) stages it in git")
        try await press("Discard…", inRowOf: "a.txt", kit, &verdict)
        try await kit.pause(.seconds(1))
        kit.recordTexts(driver.projectWindow(Self.repo), "after Discard… on a.txt: confirmation expected")
        await kit.shot("Discard… pressed: confirmation shown")
        verdict.expect(kit.read("\(Self.repo)/a.txt") == "one changed\n", "Discard… alone does not discard a.txt")
        _ = try driver.answer(["Cancel"])
        try await commit(kit, &verdict)
    }

    /// The Changes row of `name`: an element labelled "<name>, <status>" (rows carry Stage / Discard… as named
    /// actions, not as child buttons).
    @MainActor
    static func row(_ name: String, _ kit: AuditBasicSupport) -> AXElement? {
        kit.driver.projectWindow(repo).flatMap { window in
            EditorAX.first(under: window) { ($0.label ?? "").hasPrefix("\(name), ") }
        }
    }

    @MainActor
    private func press(
        _ label: String,
        inRowOf name: String,
        _ kit: AuditBasicSupport,
        _ verdict: inout EditorVerdict
    ) async throws {
        guard let row = Self.row(name, kit),
              let action = row.actionNames.first(where: { V1ActionName.matches($0, label) })
        else {
            verdict.expect(false, "row \(name) has a \(label) action (AX)")
            return
        }
        try kit.driver.gate.perform(action, on: row)
    }

    @MainActor
    private func commit(_ kit: AuditBasicSupport, _ verdict: inout EditorVerdict) async throws {
        let driver = kit.driver
        let field = try driver.requireCommitField(in: Self.repo)
        try driver.gate.setAttribute(kAXFocusedAttribute, to: kCFBooleanTrue, on: field)
        try await driver.gate.type("Change the spaced file")
        try await kit.pause()
        verdict.note("commit field after typing: \(String(reflecting: field.valueText))")
        guard let window = driver.projectWindow(Self.repo),
              let button = EditorAX.named("Commit", roles: [kAXButtonRole], under: window)
        else {
            verdict.expect(false, "a Commit button (AX)")
            return
        }
        try driver.gate.press(button)
        let committed = try await Waiter.until(timeout: .seconds(8)) {
            try await kit.git(Self.repo, ["log", "-1", "--format=%s"]).contains("Change the spaced file")
        }
        verdict.expect(committed, "Commit makes the commit with the typed message")
        try await kit.pause(.seconds(1))
        kit.recordTexts(driver.projectWindow(Self.repo), "after Commit")
        await kit.shot("after Commit: list refreshed, field cleared")
    }

    @MainActor
    private func edgeRepos(_ kit: AuditBasicSupport) -> [(AuditBasicEdgeRepo, () async throws -> Void)] {
        [
            (.noCommit, { try await kit.makeRepo("ab-nocommit", files: ["first.txt": "1\n"], commit: false) }),
            (.detached, {
                try await kit.makeRepo("ab-detached", files: ["f.txt": "1\n"])
                try kit.write("2\n", to: "ab-detached/f.txt")
                try await kit.git("ab-detached", ["commit", "-q", "-am", "Second"])
                try await kit.git("ab-detached", ["checkout", "-q", "--detach", "HEAD~1"])
            }),
            (.merge, {
                try await kit.makeRepo("ab-merge", files: ["f.txt": "base\n"])
                try await kit.git("ab-merge", ["checkout", "-q", "-b", "other"])
                try kit.write("other\n", to: "ab-merge/f.txt")
                try await kit.git("ab-merge", ["commit", "-q", "-am", "Other"])
                try await kit.git("ab-merge", ["checkout", "-q", FixtureContents.branch])
                try kit.write("mine\n", to: "ab-merge/f.txt")
                try await kit.git("ab-merge", ["commit", "-q", "-am", "Mine"])
                try await kit.git("ab-merge", ["merge", "other"])
            }),
            (.plain, {
                kit.remove("ab-plain")
                try kit.write("plain\n", to: "ab-plain/plain.txt")
            }),
        ]
    }
}
