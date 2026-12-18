import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The sidebar header is as tall while the git status is not known as after it came (`SidebarBranchButton`): the
/// navigator and the file tree under it do not move when the branch line appears (FLAKE0120: hosted a14 runs
/// 49561144254 and 49462888487, where the tree moved 15 pt down under a double click).
@MainActor
struct SidebarHeaderHeightTests {
    private static let root = URL(filePath: "/Developer/Kite", directoryHint: .isDirectory)

    @Test(arguments: [
        GitPanelState.notARepository,
        .ready(GitStatusPresentation(status: GitStatusFactory.status())),
    ])
    func headerKeepsItsHeightUntilTheStatusComes(known: GitPanelState) {
        let workspace = WorkspaceFixture().makeWorkspace(project: Self.root)
        let unknown = height(of: workspace, line: SidebarBranchLine(state: .loading))
        let shown = height(of: workspace, line: SidebarBranchLine(state: known))
        #expect(SidebarBranchLine(state: .loading) == nil)
        #expect(SidebarBranchLine(state: known) != nil)
        #expect(unknown == shown, "loading \(unknown) pt, \(known) \(shown) pt")
    }

    private func height(of workspace: WorkspaceViewModel, line: SidebarBranchLine?) -> CGFloat {
        let header = SidebarHeaderView(
            projectName: "Kite", branchLine: line, branchPopup: workspace.branchPopup,
            toggleBranches: workspace.toggleBranches, tree: workspace.tree
        )
        .environment(\.titlebarGeometry, TitlebarGeometry(rowHeight: 0, leadingInset: 0))
        return NSHostingView(rootView: header).fittingSize.height
    }
}
