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
                .uiFont(Typography.welcomeRecentsHeader)
                .foregroundStyle(palette.secondaryLabel)
                .accessibilityAddTraits(.isHeader)
                .allowsHitTesting(false) // Title-band space: the drag strip behind it gets the clicks.
            Spacer(minLength: scale.length(Layout.spacingMedium))
            Menu {
                Button("menu.clearRecents") {
                    viewModel.clearRecents()
                }
            } label: {
                Image(systemName: SymbolName.recentsMenu)
                    .uiFont(Typography.welcomeRecentsMenu)
            }
            .menuStyle(.button)
            .buttonStyle(IconButtonStyle(surface: .panel))
            .menuIndicator(.hidden)
            .frame(
                width: scale.length(Layout.welcomeRecentsMenuSize),
                height: scale.length(Layout.welcomeRecentsMenuSize)
            )
            .disabled(!viewModel.hasRecentProjects)
            .accessibilityLabel(Text("welcome.recents.more"))
            .help(Text("welcome.recents.more"))
        }
        .padding(.leading, scale.length(Layout.welcomeRecentsHeaderInset))
        .padding(.trailing, scale.length(Layout.welcomeRecentsRowInset))
        .frame(height: scale.length(Layout.welcomeRecentsHeaderHeight))
        // The header's top lies in the window's title band: its empty space (and the title, which takes no clicks)
        // acts as the title bar, so a double click runs the action read at the click (`TitlebarDoubleClickMonitor`).
        .background { WindowDragStrip() }
    }
}
