import ApplicationServices
import Foundation
import LiveCheckCore

/// IW.hunk (HUNKS K6, classic mode): the diff tab's hunk chips with the real pointer. iw-hunks/f.txt has twenty lines
/// with lines 2 and 18 edited, so its unstaged diff has two hunks. A real click on its Changes row opens the diff; a
/// real click on the second hunk's Stage Hunk stages exactly that hunk, once, and keeps the copy's project window
/// focused; a real click on Discard Hunk… only asks, and Cancel keeps the file as it was. The sidebar goes back to
/// Files at the end.
struct IdleHunkCheck: Check {
    let id = "IW.hunk"
    static let repo = "iw-hunks"
    static let file = "f.txt"
    static let stageHunk = "Stage Hunk" // Git git.hunk.stage
    static let discardHunk = "Discard Hunk…" // Git git.hunk.discard
    static let cancel = "Cancel"
    static let filesTab = "Files" // Workspace sidebar.files

    static var original: String {
        (1 ... 20).map { "line \($0)\n" }.joined()
    }

    static var edited: String {
        (1 ... 20).map { $0 == 2 ? "EDIT 2\n" : $0 == 18 ? "EDIT 18\n" : "line \($0)\n" }.joined()
    }

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        try await runOnMain(context)
    }

    @MainActor
    private func runOnMain(_ context: CheckContext) async throws -> CheckOutcome {
        let kit = AuditBasicSupport(context: context)
        let idle = IdleWindowSupport(context: context)
        try await kit.makeRepo(Self.repo, files: [Self.file: Self.original])
        try kit.write(Self.edited, to: "\(Self.repo)/\(Self.file)")
        // The sidebar's tool window is an app setting: put Files back, or the next check opens its project on Changes.
        let cleanup = { @MainActor in try await showFiles(kit) }
        return try await kit.driver.session([Self.repo], restore: {}, cleanup: cleanup) { verdict in
            try await idle.step("open diff", &verdict) { try await openDiff(kit, &$0) }
            try await idle.step("Stage Hunk", &verdict) { try await stage(kit, &$0) }
            try await idle.step("Discard Hunk", &verdict) { try await discard(kit, &$0) }
        }
    }

    @MainActor
    private func showFiles(_ kit: AuditBasicSupport) async throws {
        guard let window = kit.driver.projectWindow(Self.repo),
              let files = EditorAX.named(Self.filesTab, roles: [kAXButtonRole], under: window)
        else { throw EditorCheckError.notFound("sidebar chip \(Self.filesTab) in \(Self.repo)") }
        try kit.driver.gate.press(files)
        try await kit.pause()
    }

    @MainActor
    private func click(_ element: AXElement, _ what: String, _ kit: AuditBasicSupport) async throws {
        guard let frame = EditorAX.frame(element) else { throw EditorCheckError.notFound("frame of \(what)") }
        try await kit.driver.gate.pointerClick(at: CGPoint(x: frame.midX, y: frame.midY))
    }

    /// The hunk chips named `name`, top to bottom.
    @MainActor
    private func chips(_ name: String, _ kit: AuditBasicSupport) -> [AXElement] {
        guard let window = kit.driver.projectWindow(Self.repo) else { return [] }
        return EditorAX.all(under: window) { EditorAX.names($0).contains(name) && $0.role == kAXButtonRole }
            .sorted { (EditorAX.frame($0)?.minY ?? 0) < (EditorAX.frame($1)?.minY ?? 0) }
    }

    @MainActor
    private func openDiff(_ kit: AuditBasicSupport, _ verdict: inout EditorVerdict) async throws {
        try await kit.driver.showChanges(in: Self.repo)
        let row = try await Waiter.until(timeout: IdleWindowSupport.waitForUI) {
            kit.driver.projectWindow(Self.repo).flatMap { window in
                EditorAX.first(under: window) { ($0.label ?? "").hasPrefix("\(Self.file), ") }
            } != nil
        }
        guard row, let element = kit.driver.projectWindow(Self.repo).flatMap({ window in
            EditorAX.first(under: window) { ($0.label ?? "").hasPrefix("\(Self.file), ") }
        }) else {
            verdict.expect(false, "Changes lists \(Self.file)")
            return
        }
        try await click(element, "the \(Self.file) row", kit)
        let shown = try await Waiter.until(timeout: IdleWindowSupport.waitForUI) {
            chips(Self.stageHunk, kit).count == 2
        }
        await kit.shot("diff of \(Self.file): two hunks with chips")
        verdict.expect(shown, "the diff shows Stage Hunk on both hunks (saw \(chips(Self.stageHunk, kit).count))")
    }

    @MainActor
    private func stage(_ kit: AuditBasicSupport, _ verdict: inout EditorVerdict) async throws {
        guard let second = chips(Self.stageHunk, kit).last else {
            verdict.expect(false, "a second Stage Hunk chip")
            return
        }
        let windowBefore = kit.driver.projectWindow(Self.repo)?.title
        try await click(second, "the second hunk's Stage Hunk", kit)
        let staged = try await Waiter.until(timeout: .seconds(6)) {
            try await kit.git(Self.repo, ["diff", "--cached"]).contains("+EDIT 18")
        }
        try await kit.pause(.seconds(1))
        let cached = try await kit.git(Self.repo, ["diff", "--cached"])
        let unstaged = try await kit.git(Self.repo, ["diff"])
        await kit.shot("after Stage Hunk on the second hunk")
        verdict.expect(staged, "a real click on the second Stage Hunk stages line 18")
        verdict.expect(!cached.contains("EDIT 2\n"), "the first hunk stays unstaged")
        verdict.expect(unstaged.contains("+EDIT 2"), "the first hunk is still in the unstaged diff")
        verdict.expect(cached.components(separatedBy: "+EDIT 18").count == 2, "the hunk is staged once")
        let focused = kit.driver.projectWindow(Self.repo)
        verdict.expect(focused?.title == windowBefore, "the project window keeps its title and stays (no focus steal)")
        verdict.note("focused element after the click: \(IdleWindowSupport(context: kit.context).focusedDescription())")
    }

    @MainActor
    private func discard(_ kit: AuditBasicSupport, _ verdict: inout EditorVerdict) async throws {
        guard let chip = chips(Self.discardHunk, kit).first else {
            verdict.expect(false, "a Discard Hunk… chip on the remaining hunk")
            return
        }
        try await click(chip, "Discard Hunk…", kit)
        let asked = try await kit.driver.answerIfAsked([Self.cancel])
        await kit.shot("Discard Hunk… answered Cancel")
        verdict.expect(asked != nil, "Discard Hunk… asks first")
        try await kit.pause(.seconds(1))
        verdict.expect(kit.read("\(Self.repo)/\(Self.file)") == Self.edited, "Cancel keeps \(Self.file) as it was")
    }
}
