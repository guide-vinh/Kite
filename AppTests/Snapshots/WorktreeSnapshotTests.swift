import AppKit
import CoreKit
import GitKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), G5: New AI Session in New Worktree…'s name sheet in Kite Sky Medium
/// light (the suggestion, usable) and Extra Large dark (a name with a space: its issue under the field, a long folder
/// path middle-truncated), and Remove Worktree…'s second dialog (the files that are lost) as the `NSAlert` SwiftUI
/// presents for `.alert` on macOS, with the dialog's exact texts. Files: `worktree-sheet-<theme>-<size>-<appearance>`
/// and `worktree-loss-alert-<appearance>`.
@MainActor
struct WorktreeSnapshotTests {
    private static let themes: [ThemeID] = [.kiteSky]
    private static let sizes: [UITextSize] = [.medium, .extraLarge]
    private static let longContainer = URL(
        filePath: "/Users/sample/Developer/clients/northwind-harbor/kite-workspaces/harbor-app-worktrees",
        directoryHint: .isDirectory
    )

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func nameSheet() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for theme in matrix.themes(Self.themes) {
            for size in matrix.sizes(Self.sizes) {
                for (name, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                    let prompt = Self.prompt(name: size == .medium ? "ai-session-3" : "fix login flow")
                    let sheet = WorktreeNameSheet(prompt: prompt, cancel: {})
                        .environment(\.palette, Palette(theme: theme))
                        .environment(\.uiScale, size.scale)
                        .background(Color(nsColor: .windowBackgroundColor))
                    let fitting = NSHostingView(rootView: sheet).fittingSize
                    let window = SnapshotRenderer.window(with: sheet, appearance: appearance, size: fitting)
                    let file = "worktree-sheet-\(theme.rawValue)-\(size.rawValue)"
                    try await SnapshotRenderer.render(window, name: file, appearance: name, in: directory)
                    window.close()
                }
            }
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func lossAlert() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let files = ["Sources/Login/LoginView.swift", "Sources/Login/LoginModel.swift", "Tests/LoginTests.swift"]
            + (1 ... 9).map { "Resources/strings-\($0).json" }
        let step = WorktreeRemovalStep.confirmLoss(WorktreeFixtures.check(changed: files, unmerged: 2))
        for (name, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let alert = NSAlert()
            alert.messageText = WorktreeRemovalText.title(step)
            alert.informativeText = WorktreeRemovalText.message(step)
            alert.addButton(withTitle: WorktreeRemovalText.cancel())
            alert.addButton(withTitle: WorktreeRemovalText.destructiveButton(step)).hasDestructiveAction = true
            alert.window.appearance = NSAppearance(named: appearance)
            alert.layout()
            try await SnapshotRenderer.render(
                alert.window,
                name: "worktree-loss-alert",
                appearance: name,
                in: directory
            )
        }
    }

    private static func prompt(name: String) -> WorktreeNamePromptViewModel {
        let context = GitWorktreeContext(
            mainWorktree: longContainer.deletingLastPathComponent().appending(path: "harbor-app"),
            containerFolder: longContainer, currentBranch: "main", isSubmodule: false, isBare: false,
            existingBranches: ["main"], existingFolderNames: [], suggestedBranch: "ai-session-3", worktrees: []
        )
        let prompt = WorktreeNamePromptViewModel(
            project: context.mainWorktree, context: context,
            issues: {
                GitBranchNameRules.issues(for: $0, existingBranches: $1.existingBranches, existingFolderNames: [])
            },
            add: { _ throws(GitError) in throw GitError.worktreeAddFailed(output: "") },
            finish: { _ in }
        )
        prompt.name = name
        return prompt
    }
}
