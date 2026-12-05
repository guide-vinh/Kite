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
    @Environment(\.locale) private var locale
    /// Open Folder… takes the keyboard when the window opens (AUDIT3 WL5/KB3): without a first control the Welcome
    /// window's Tab went nowhere. Only with keyboard navigation on does a button take focus at all.
    @FocusState private var isOpenFolderFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            ErrorBannerView(message: viewModel.bannerMessage(locale: locale), dismiss: viewModel.dismissBanner)
                .padding(.top, Layout.titlebarRowHeight)
            brand
                .padding(
                    .top,
                    scale.length(viewModel.bannerMessage == nil ? Layout.welcomeIconTopPadding : Layout.spacingXLarge)
                )
            Spacer(minLength: scale.length(Layout.spacingXLarge))
            openFolderButton
            hint
                .padding(.top, scale.length(Layout.welcomeButtonHintGap))
                .padding(.bottom, scale.length(Layout.welcomeBottomPadding))
        }
        .padding(.horizontal, scale.length(Layout.welcomeBrandSidePadding))
        .multilineTextAlignment(.center)
        .defaultFocus($isOpenFolderFocused, true)
        .onAppear {
            // On the next main-actor turn, as `SettingsControlFocusModifier` does: a focus set while the window first
            // appears is replaced by the window's own (none here, so Tab went nowhere).
            Task { @MainActor in
                isOpenFolderFocused = true
            }
        }
    }

    private var brand: some View {
        VStack(spacing: 0) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .frame(width: scale.length(Layout.welcomeIconSize), height: scale.length(Layout.welcomeIconSize))
                .accessibilityHidden(true)
            Text(verbatim: viewModel.windowTitle)
                .uiFont(Typography.welcomeTitle)
                .tracking(Typography.welcomeTitleTracking)
                .foregroundStyle(palette.label)
                .padding(.top, scale.length(Layout.welcomeIconTitleGap))
                .accessibilityAddTraits(.isHeader)
            Text("welcome.subtitle")
                .uiFont(Typography.welcomeTagline)
                .foregroundStyle(palette.secondaryLabel)
                .padding(.top, scale.length(Layout.welcomeTitleTaglineGap))
            if let version = viewModel.versionText(bundle: LocalizedBundle.bundle(for: locale), locale: locale) {
                Text(verbatim: version)
                    .uiFont(Typography.welcomeVersion)
                    .foregroundStyle(palette.secondaryLabel)
                    .padding(.top, scale.length(Layout.welcomeTaglineVersionGap))
            }
        }
    }

    private var openFolderButton: some View {
        Button(action: openFolder) {
            HStack(spacing: scale.length(Layout.welcomeButtonInnerGap)) {
                Image(systemName: SymbolName.openFolder)
                    .uiFont(Typography.welcomeButtonGlyph)
                    .accessibilityHidden(true)
                Text("welcome.openFolder")
                    .uiFont(Typography.welcomeButton)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PrimaryButtonStyle(height: Layout.welcomeButtonHeight, cornerRadius: Layout.Radius.group))
        .keyboardStopAccessibility(label: Text("welcome.openFolder"), action: openFolder)
        .focused($isOpenFolderFocused)
    }

    private var hint: some View {
        HStack(spacing: scale.length(Layout.welcomeHintGap)) {
            if let shortcut = keymap.shortcut(for: .openFolder) {
                KeyCapView(text: shortcut.displayText())
            }
            Text("welcome.dropHint")
                .uiFont(Typography.welcomeTagline)
                .foregroundStyle(palette.secondaryLabel)
        }
    }
}
