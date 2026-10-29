import AppKit
import SwiftUI

/// Shown when no project is open: Open Folder… and the recent projects list.
struct WelcomeView: View {
    let viewModel: ProjectPickerViewModel

    var body: some View {
        VStack(spacing: Layout.welcomeSectionSpacing) {
            header
            Button("welcome.openFolder") {
                Task { await viewModel.openFolderFromPicker() }
            }
            .controlSize(.large)
            .buttonStyle(.borderedProminent)
            recents
        }
        .frame(maxWidth: Layout.welcomeContentWidth)
        .padding(Layout.welcomePadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .task(id: viewModel.recentURLs) {
            await viewModel.refreshAvailability()
        }
    }

    private var header: some View {
        VStack(spacing: Layout.projectSummarySpacing) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .frame(width: Layout.welcomeIconSize, height: Layout.welcomeIconSize)
                .accessibilityHidden(true)
            Text(verbatim: viewModel.welcomeTitle)
                .font(.largeTitle)
            Text("welcome.subtitle")
                .foregroundStyle(.secondary)
        }
    }

    private var recents: some View {
        VStack(alignment: .leading, spacing: Layout.projectSummarySpacing) {
            Text("welcome.recents.title")
                .font(.headline)
            RecentProjectsListView(items: viewModel.recentItems) { item in
                Task { await viewModel.openRecent(item) }
            } onRemove: { item in
                viewModel.removeRecent(item.url)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
