import Foundation
@testable import Kite
import Testing

/// Brief 49 fix round 2, R2: the editor's "No file open" state makes way under the Command History card, as it does
/// under the discard and amend cards; otherwise the last letter of its "Open folder" hint peeked out at the card's
/// right edge (`p2-history-list-small-en-*`).
@MainActor
struct CommandHistoryEmptyStateTests {
    @Test func theEmptyStateHidesWhileTheCardIsOpen() {
        let fixture = WorkspaceFixture()
        let workspace = fixture.makeWorkspace(project: URL(filePath: "/projects/maple", directoryHint: .isDirectory))
        defer { workspace.close() }
        #expect(!workspace.hidesEditorEmptyState)
        workspace.showCommandHistory()
        #expect(workspace.commandHistory.isPresented)
        #expect(workspace.hidesEditorEmptyState)
        workspace.commandHistory.dismiss()
        #expect(!workspace.hidesEditorEmptyState)
    }
}
