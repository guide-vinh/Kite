import AppKit
import SwiftUI

/// Shown when no project is open, under a hidden title bar: the brand column (app icon, title, Open Folder… and
/// its shortcut hint) beside the 380 pt recent projects column on the sidebar material. The error banner spans the
/// top, under the traffic lights.
struct WelcomeView: View {
    let viewModel: ProjectPickerViewModel

    var body: some View {
        VStack(spacing: 0) {
            ErrorBannerView(viewModel: viewModel)
            HStack(spacing: 0) {
                brandColumn
                Palette.separator
                    .frame(width: Layout.hairlineWidth)
                    .ignoresSafeArea()
                RecentProjectsListView(items: viewModel.recentItems) { item in
                    Task { await viewModel.openRecent(item) }
                } onRemove: { item in
                    viewModel.removeRecent(item.url)
                }
                .frame(width: Layout.recentsColumnWidth)
                .frame(maxHeight: .infinity)
                .background {
                    MaterialBackground(material: Palette.sidebarMaterial)
                        .ignoresSafeArea()
                }
            }
        }
        .background {
            Palette.controlBackground
                .ignoresSafeArea()
        }
        .task(id: viewModel.recentURLs) {
            await viewModel.refreshAvailability()
        }
    }

    private var brandColumn: some View {
        VStack(spacing: Layout.spacingMedium) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .frame(width: Layout.welcomeIconSize, height: Layout.welcomeIconSize)
                .accessibilityHidden(true)
            Text(verbatim: viewModel.welcomeTitle)
                .font(Typography.welcomeTitle)
                .foregroundStyle(Palette.label)
                .padding(.top, Layout.spacingXLarge)
            Text("welcome.subtitle")
                .font(Typography.welcomeSubtitle)
                .foregroundStyle(Palette.secondaryLabel)
            openFolderButton
                .padding(.top, Layout.spacingXXLarge)
        }
        .multilineTextAlignment(.center)
        .padding(Layout.spacingXXLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var openFolderButton: some View {
        VStack(spacing: Layout.spacingMedium) {
            Button("welcome.openFolder") {
                Task { await viewModel.openFolderFromPicker() }
            }
            .controlSize(.large)
            .buttonStyle(.borderedProminent)
            .tint(Palette.primaryButtonFill)
            Text(verbatim: ShortcutRegistry.shortcut(for: .openFolder).displayText())
                .font(Typography.callout)
                .foregroundStyle(Palette.secondaryLabel)
                .accessibilityHidden(true)
        }
    }
}
