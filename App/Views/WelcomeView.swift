import AppKit
import SwiftUI

/// The Welcome window's content, shown when no project window is open, under a hidden title bar: the brand column
/// (half the window: app icon with a soft glow, title, subtitle, Open Folder… with its ⌘O key cap) on the hero
/// gradient, beside the recent projects column on the content background, its group vertically centred.
/// The error banner spans the top, under the traffic lights.
struct WelcomeView: View {
    let viewModel: ProjectPickerViewModel
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.palette) private var palette
    @Environment(\.keymap) private var keymap

    private var presenter: ProjectWindowPresenter {
        ProjectWindowPresenter(openWindow: openWindow, dismissWindow: dismissWindow)
    }

    var body: some View {
        VStack(spacing: 0) {
            ErrorBannerView(message: viewModel.bannerMessage, dismiss: viewModel.dismissBanner)
            HStack(spacing: 0) {
                brandColumn
                    .containerRelativeFrame(.horizontal) { width, _ in
                        width * Layout.welcomeBrandColumnFraction
                    }
                palette.separator
                    .frame(width: Layout.hairlineWidth)
                    .ignoresSafeArea()
                RecentProjectsListView(items: viewModel.recentItems, icons: viewModel.icons) { item in
                    Task {
                        if let project = await viewModel.openRecent(item, reportingTo: nil) {
                            presenter.present(project)
                        }
                    }
                } onRemove: { item in
                    viewModel.removeRecent(item.url)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    palette.contentBackground
                        .ignoresSafeArea()
                }
            }
        }
        .background {
            palette.contentBackground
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
                .background {
                    Ellipse()
                        .fill(palette.heroGlow)
                        .frame(width: Layout.welcomeGlowWidth, height: Layout.welcomeGlowHeight)
                        .allowsHitTesting(false)
                }
                .accessibilityHidden(true)
            Text(verbatim: viewModel.welcomeTitle)
                .font(Typography.welcomeTitle)
                .tracking(Typography.welcomeTitleTracking)
                .foregroundStyle(palette.label)
                .padding(.top, Layout.spacingXLarge)
            Text("welcome.subtitle")
                .font(Typography.welcomeSubtitle)
                .foregroundStyle(palette.secondaryLabel)
            openFolderRow
                .padding(.top, Layout.spacingXXLarge)
        }
        .multilineTextAlignment(.center)
        .padding(Layout.spacingXXLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            palette.heroGradient
                .ignoresSafeArea()
        }
    }

    /// The prominent Open Folder… button (folder glyph, then title) with its ⌘O key cap beside it, on one row.
    private var openFolderRow: some View {
        HStack(spacing: Layout.keyCapSpacing) {
            Button {
                Task {
                    if let project = await viewModel.openFolderFromPicker(reportingTo: nil) {
                        presenter.present(project)
                    }
                }
            } label: {
                Label("welcome.openFolder", systemImage: SymbolName.openFolder)
            }
            .controlSize(.large)
            .buttonStyle(.borderedProminent)
            .tint(palette.primaryButtonFill)
            if let shortcut = keymap.shortcut(for: .openFolder) {
                KeyCapView(text: shortcut.displayText())
            }
        }
    }
}
