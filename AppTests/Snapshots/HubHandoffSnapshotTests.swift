import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), G9: Send to Coordinator…'s sheet in Kite Sky Medium light and Extra
/// Large dark (a targeted render: `HubHandoffSnapshotTests/sheet()`), with a hub path holding a space (the typed line
/// quotes it), a waiting Claude Code session, four changed files (one renamed) and a note. Files:
/// `handoff-sheet-<theme>-<size>-<light|dark>.png`.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct HubHandoffSnapshotTests {
    private static let themes: [ThemeID] = [.kiteSky]
    private static let sizes: [UITextSize] = [.medium, .extraLarge]
    private static let project = URL(filePath: "/Users/sample/Developer/harbor-app", directoryHint: .isDirectory)
    private static let hub = URL(filePath: "/Users/sample/Documents/Kite Hub", directoryHint: .isDirectory)
    private static let created = Date(timeIntervalSince1970: 1_795_000_000)

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func sheet() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for theme in matrix.themes(Self.themes) {
            for size in matrix.sizes(Self.sizes) {
                for (name, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                    let file = "handoff-sheet-\(theme.rawValue)-\(size.rawValue)"
                    try await render(
                        theme: theme,
                        size: size,
                        appearance: appearance,
                        as: file,
                        name: name,
                        in: directory
                    )
                }
            }
        }
    }

    private func render(
        theme: ThemeID, size: UITextSize, appearance: NSAppearance.Name, as file: String, name: String,
        in directory: URL
    ) async throws {
        let sheet = try HubHandoffSheet(draft: Self.draft(), cancel: {}, send: {})
            .environment(\.palette, Palette(theme: theme))
            .environment(\.uiScale, size.scale)
            .background(Color(nsColor: .windowBackgroundColor))
        let fitting = NSHostingView(rootView: sheet).fittingSize
        let window = SnapshotRenderer.window(with: sheet, appearance: appearance, size: fitting)
        try await SnapshotRenderer.render(window, name: file, appearance: name, in: directory)
        window.close()
    }

    private static func draft() throws -> HubHandoffDraft {
        let target = TerminalNotificationTarget(project: project, tab: UUID())
        let session = HubHandoffSession(
            target: target, project: project, branch: "feature/login-flow", agent: .claude,
            resumeID: "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10", state: .needsYou(reason: .permission),
            contextPercent: 72
        )
        let file = HubHandoffFileName.folder(in: hub)
            .appending(path: HubHandoffFileName.name(created: created, project: "harbor-app", attempt: 1))
        let line = try #require(HubHandoffPointer.line(file: file))
        let draft = HubHandoffDraft(session: session, hub: hub, file: file, line: line, created: created)
        draft.changes = .listed([
            GitSessionChange(path: GitRepositoryPath("Sources/Login/LoginView.swift"), kind: .modified),
            GitSessionChange(path: GitRepositoryPath("Sources/Login/LoginModel.swift"), kind: .added),
            GitSessionChange(
                path: GitRepositoryPath("Tests/Login Tests.swift"), originalPath: GitRepositoryPath("Tests/Old.swift"),
                kind: .renamed
            ),
            GitSessionChange(path: GitRepositoryPath("docs/ghi chú.md"), kind: .deleted),
        ])
        draft.note = "Tests pass locally. Please review, then merge after the release branch is cut."
        return draft
    }
}
