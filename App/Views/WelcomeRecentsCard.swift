import SwiftUI

/// The Welcome window's recent projects as a floating card (Floating Glass spec §2, §4: level 1, focused shadow):
/// the 38 pt header ("Recent Projects" 11 semibold and the `ellipsis` menu with Clear Recent Projects) over the rows
/// (`RecentProjectsListView`), whose branch lines load once per appearance (`RecentBranchesViewModel`).
struct WelcomeRecentsCard: View {
    let viewModel: ProjectPickerViewModel
    let onOpen: (RecentProjectItem) -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            header
            RecentProjectsListView(
                items: viewModel.recentItems,
                branch: { viewModel.recentBranches?.branch(for: $0.url) },
                onOpen: onOpen
            ) { item in
                viewModel.removeRecent(item.url)
            }
        }
        .task {
            // Once per Welcome appearance (round 3): the available recents' branches, through `GitService`.
            await viewModel.recentBranches?.load(viewModel.recentItems.filter(\.isAvailable).map(\.url))
        }
        .background { FloatingCardBackground(isFocused: true) }
        .clipShape(RoundedRectangle(cornerRadius: Layout.Radius.panel, style: .continuous))
    }

    private var header: some View {
        HStack(spacing: 0) {
            Text("welcome.recents.title")
                .font(Typography.welcomeRecentsHeader)
                .foregroundStyle(palette.secondaryLabel)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: scale.length(Layout.spacingMedium))
            Menu {
                Button("menu.clearRecents") {
                    viewModel.clearRecents()
                }
            } label: {
                Image(systemName: SymbolName.recentsMenu)
                    .font(Typography.welcomeRecentsMenu)
            }
            .menuStyle(.button)
            .buttonStyle(IconButtonStyle(surface: .panel))
            .menuIndicator(.hidden)
            .frame(width: Layout.welcomeRecentsMenuSize, height: Layout.welcomeRecentsMenuSize)
            .disabled(!viewModel.hasRecentProjects)
            .accessibilityLabel(Text("welcome.recents.more"))
            .help(Text("welcome.recents.more"))
        }
        .padding(.leading, Layout.welcomeRecentsHeaderInset)
        .padding(.trailing, Layout.welcomeRecentsRowInset)
        .frame(height: Layout.welcomeRecentsHeaderHeight)
    }
}
