import AppKit
import SwiftUI

/// The Welcome window's brand column (Floating Glass spec §2): under the traffic lights the error banner, then the app
/// icon (104 pt, no shadow: it rests on the shell's glow), the app name (30 bold), the subtitle (13), the version
/// (11), and at the bottom the full-width Open Folder… button (36 pt, `PrimaryButtonFill`) over the ⌘O key cap with
/// "or drop a folder on this window".
struct WelcomeBrandColumn: View {
    let viewModel: ProjectPickerViewModel
    let openFolder: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.keymap) private var keymap

    var body: some View {
        VStack(spacing: 0) {
            ErrorBannerView(message: viewModel.bannerMessage, dismiss: viewModel.dismissBanner)
                .padding(.top, Layout.titlebarRowHeight)
            brand
                .padding(
                    .top,
                    viewModel.bannerMessage == nil ? Layout.welcomeIconTopPadding : scale.length(Layout.spacingXLarge)
                )
            Spacer(minLength: scale.length(Layout.spacingXLarge))
            openFolderButton
            hint
                .padding(.top, Layout.welcomeButtonHintGap)
                .padding(.bottom, Layout.welcomeBottomPadding)
        }
        .padding(.horizontal, Layout.welcomeBrandSidePadding)
        .multilineTextAlignment(.center)
    }

    private var brand: some View {
        VStack(spacing: 0) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .frame(width: Layout.welcomeIconSize, height: Layout.welcomeIconSize)
                .accessibilityHidden(true)
            Text(verbatim: viewModel.windowTitle)
                .font(Typography.welcomeTitle)
                .tracking(Typography.welcomeTitleTracking)
                .foregroundStyle(palette.label)
                .padding(.top, Layout.welcomeIconTitleGap)
                .accessibilityAddTraits(.isHeader)
            Text("welcome.subtitle")
                .font(Typography.welcomeTagline)
                .foregroundStyle(palette.secondaryLabel)
                .padding(.top, Layout.welcomeTitleTaglineGap)
            if let version = viewModel.versionText {
                Text(verbatim: version)
                    .font(Typography.welcomeVersion)
                    .foregroundStyle(palette.secondaryLabel)
                    .padding(.top, Layout.welcomeTaglineVersionGap)
            }
        }
    }

    private var openFolderButton: some View {
        Button(action: openFolder) {
            HStack(spacing: Layout.welcomeButtonInnerGap) {
                Image(systemName: SymbolName.openFolder)
                    .font(Typography.welcomeButtonGlyph)
                    .accessibilityHidden(true)
                Text("welcome.openFolder")
                    .font(Typography.welcomeButton)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PrimaryButtonStyle(height: Layout.welcomeButtonHeight, cornerRadius: Layout.Radius.group))
    }

    private var hint: some View {
        HStack(spacing: Layout.welcomeHintGap) {
            if let shortcut = keymap.shortcut(for: .openFolder) {
                KeyCapView(text: shortcut.displayText())
            }
            Text("welcome.dropHint")
                .font(Typography.welcomeTagline)
                .foregroundStyle(palette.secondaryLabel)
        }
    }
}
