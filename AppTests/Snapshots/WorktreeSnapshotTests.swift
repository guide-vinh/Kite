import AppKit
import CoreKit
import GitKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), G5: New AI Session in New Worktree…'s name sheet in Kite Sky Medium
/// light and Extra Large dark, each with a valid name (`fix/login-flow`: the folder line shows the slug the service
/// creates, the long path middle-truncated) and an invalid one (`fix login flow`: its issue under the field, no folder
/// line), and Remove Worktree…'s second dialog (the files that are lost) as the `NSAlert` SwiftUI presents for
/// `.alert` on macOS, with the dialog's exact texts. Files:
/// `worktree-sheet-<theme>-<size>-<valid|invalid>-<appearance>`
/// and `worktree-loss-alert-<appearance>`.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct WorktreeSnapshotTests {
    private static let themes: [ThemeID] = [.kiteSky]
    private static let sizes: [UITextSize] = [.medium, .extraLarge]
    private static let longContainer = URL(
        filePath: "/Users/sample/Developer/clients/blue-heron/kite-workspaces/harbor-app-worktrees",
        directoryHint: .isDirectory
    )

    /// The two names each size and appearance is rendered with.
    private static let names = [("valid", "fix/login-flow"), ("invalid", "fix login flow")]

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func nameSheet() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for theme in matrix.themes(Self.themes) {
            for size in matrix.sizes(Self.sizes) {
                for (name, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                    for (variant, branch) in Self.names {
                        let file = "worktree-sheet-\(theme.rawValue)-\(size.rawValue)-\(variant)"
                        try await render(
                            Self.prompt(name: branch), theme: theme, size: size, appearance: appearance,
                            as: file, name: name, in: directory
                        )
                    }
                }
            }
        }
    }

    private func render(
        _ prompt: WorktreeNamePromptViewModel, theme: ThemeID, size: UITextSize, appearance: NSAppearance.Name,
        as file: String, name: String, in directory: URL
    ) async throws {
        let sheet = WorktreeNameSheet(prompt: prompt, cancel: {})
            .environment(\.palette, Palette(theme: theme))
            .environment(\.uiScale, size.scale)
            .background(Color(nsColor: .windowBackgroundColor))
        let fitting = NSHostingView(rootView: sheet).fittingSize
        let window = SnapshotRenderer.window(with: sheet, appearance: appearance, size: fitting)
        try await SnapshotRenderer.render(window, name: file, appearance: name, in: directory)
        window.close()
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
                in: directory,
                backdrop: AlertBackdrop.color(appearance)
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
