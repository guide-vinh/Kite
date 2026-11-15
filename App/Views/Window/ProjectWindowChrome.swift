import SwiftUI

/// A project window's chrome over its stack of projects (UX1-01): applied once, titled for the shown project
/// (`WorkspaceViewModel.windowTitle`), or with `placeholderTitle` while that project's workspace is not ready. The
/// title is read here, so a title change re-evaluates only this view, not the projects' views.
struct ProjectWindowChrome<Content: View>: View {
    let active: WorkspaceViewModel?
    let placeholderTitle: String
    @ViewBuilder let content: Content

    var body: some View {
        content
            .windowChrome(.workspace, title: active?.windowTitle ?? placeholderTitle)
    }
}
