import SwiftUI

/// Kite's Terms & Conditions (TERMS): the title, one line under it, the full terms as a numbered list in a scrolling
/// box, then the buttons. At launch (`.launch`, the Welcome window's sheet): Quit Kite (Esc) and Accept (Return, which
/// has the keyboard focus), enabled at once. From Kite → Terms & Conditions… (`.readOnly`, its own window): Close
/// (Return, and Esc). The default and cancel buttons are marked for assistive apps too (`SheetAccessibilityButtons`).
struct TermsDialog: View {
    /// Which buttons the dialog has.
    enum Mode {
        case launch(accept: () -> Void, quit: () -> Void)
        case readOnly(close: () -> Void)
    }

    let mode: Mode

    @FocusState private var isDefaultFocused: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.spacingLarge)) {
            VStack(alignment: .leading, spacing: scale.length(Layout.spacingXSmall)) {
                Text(verbatim: TermsText.title(bundle: bundle, locale: locale))
                    .uiFont(Typography.headline)
                    .foregroundStyle(palette.label)
                    .accessibilityAddTraits(.isHeader)
                Text(verbatim: intro)
                    .uiFont(Typography.callout)
                    .foregroundStyle(palette.secondaryLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
            terms
            buttons
                .padding(.top, scale.length(Layout.spacingXSmall))
        }
        .padding(scale.length(Layout.spacingXLarge))
        .frame(width: scale.length(Layout.termsSheetWidth))
        .background {
            SheetAccessibilityButtons(defaultID: AccessibilityID.defaultButton, cancelID: cancelID)
                .accessibilityHidden(true)
        }
        .onExitCommand(perform: exitCommand) // Esc: Quit Kite at launch, Close in the window.
        .onAppear {
            isDefaultFocused = true
        }
    }

    private var exitCommand: () -> Void {
        switch mode {
        case let .launch(_, quit): quit
        case let .readOnly(close): close
        }
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private var intro: String {
        switch mode {
        case .launch: TermsText.launchIntro(bundle: bundle, locale: locale)
        case .readOnly: TermsText.readOnlyIntro(bundle: bundle, locale: locale)
        }
    }

    private var items: [String] {
        TermsText.items(bundle: bundle, locale: locale)
    }

    private var cancelID: String {
        switch mode {
        case .launch: AccessibilityID.quit
        case .readOnly: AccessibilityID.defaultButton
        }
    }

    /// The numbered terms in a box that scrolls when they do not fit.
    private var terms: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: scale.length(Layout.spacingMedium)) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.rowInnerSpacing)) {
                        Text(verbatim: (index + 1).formatted(.number.locale(locale)) + ".")
                            .uiFont(Typography.callout)
                            .foregroundStyle(palette.secondaryLabel)
                            .monospacedDigit()
                        Text(verbatim: item)
                            .uiFont(Typography.callout)
                            .foregroundStyle(palette.label)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .textSelection(.enabled)
            .padding(scale.length(Layout.termsBoxPadding))
        }
        .frame(height: scale.length(Layout.termsTextHeight))
        .modifier(HubHandoffBox(palette: palette))
        .accessibilityIdentifier(AccessibilityID.text)
    }

    @ViewBuilder
    private var buttons: some View {
        HStack {
            Spacer()
            switch mode {
            case let .launch(accept, quit):
                let quitTitle = TermsText.quit(bundle: bundle, locale: locale)
                let acceptTitle = TermsText.accept(bundle: bundle, locale: locale)
                Button(role: .cancel, action: quit) {
                    Text(verbatim: quitTitle)
                }
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel(Text(verbatim: quitTitle))
                .accessibilityIdentifier(AccessibilityID.quit)
                defaultButton(acceptTitle, action: accept)
            case let .readOnly(close):
                defaultButton(TermsText.close(bundle: bundle, locale: locale), action: close)
            }
        }
    }

    private func defaultButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(verbatim: title)
        }
        .keyboardShortcut(.defaultAction)
        .focused($isDefaultFocused)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityIdentifier(AccessibilityID.defaultButton)
    }

    /// Identifiers the hosted tests and the live check find the dialog's parts by (not user-facing).
    enum AccessibilityID {
        static let text = "terms.text"
        static let defaultButton = "terms.default"
        static let quit = "terms.quit"
    }
}
