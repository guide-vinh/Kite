import SwiftUI

/// The coordinator's introduction (HUBINTRO), styled as Send to Coordinator…'s sheet (`HubHandoffSheet`): the rail
/// tile's glyph and "Coordinator"; what it is and how it is used; what Start does; the hub folder Start opens (with
/// `~`, middle-truncated, the full path in the accessibility value) and Change…; then Cancel (Esc) and Start (Return,
/// which has the keyboard focus). Start and Cancel are the sheet's default and cancel buttons for assistive apps too
/// (`SheetAccessibilityButtons`).
struct CoordinatorIntroSheet: View {
    let request: CoordinatorIntroRequest
    let cancel: () -> Void
    let change: () -> Void
    let start: () -> Void

    @FocusState private var isStartFocused: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.spacingLarge)) {
            header
            paragraph(CoordinatorIntroText.what(bundle: bundle, locale: locale), color: palette.label)
            paragraph(CoordinatorIntroText.how(bundle: bundle, locale: locale), color: palette.secondaryLabel)
            VStack(alignment: .leading, spacing: scale.length(Layout.spacingXSmall)) {
                Text(verbatim: CoordinatorIntroText.folderLabel(bundle: bundle, locale: locale))
                    .uiFont(Typography.callout)
                    .foregroundStyle(palette.secondaryLabel)
                    .accessibilityAddTraits(.isHeader)
                folderRow
                paragraph(
                    CoordinatorIntroText.startExplanation(bundle: bundle, locale: locale),
                    color: palette.secondaryLabel
                )
                .padding(.top, scale.length(Layout.spacingXSmall))
            }
            buttons
                .padding(.top, scale.length(Layout.spacingXSmall))
        }
        .padding(scale.length(Layout.spacingXLarge))
        .frame(width: scale.length(Layout.coordinatorIntroSheetWidth))
        .background {
            SheetAccessibilityButtons(defaultID: AccessibilityID.start, cancelID: AccessibilityID.cancel)
                .accessibilityHidden(true)
        }
        .onAppear {
            isStartFocused = true
        }
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private var header: some View {
        HStack(spacing: scale.length(Layout.spacingMedium)) {
            Image(systemName: SymbolName.railCoordinator)
                .uiFont(Typography.coordinatorIntroGlyph)
                .foregroundStyle(palette.agentMark(.claude))
                .accessibilityHidden(true)
            Text(verbatim: CoordinatorIntroText.title(bundle: bundle, locale: locale))
                .uiFont(Typography.headline)
                .foregroundStyle(palette.label)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private func paragraph(_ text: String, color: Color) -> some View {
        Text(verbatim: text)
            .uiFont(Typography.callout)
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The folder in a box, then Change….
    private var folderRow: some View {
        HStack(spacing: scale.length(Layout.spacingMedium)) {
            Text(verbatim: request.displayPath ?? CoordinatorIntroText.noFolder(bundle: bundle, locale: locale))
                .uiFont(Typography.monoSmall)
                .foregroundStyle(request.folder == nil ? palette.secondaryLabel : palette.label)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(scale.length(Layout.hubHandoffBoxPadding))
                .modifier(HubHandoffBox(palette: palette))
                .accessibilityValue(Text(verbatim: request.folder?.path(percentEncoded: false) ?? ""))
                .accessibilityIdentifier(AccessibilityID.folder)
            let changeTitle = CoordinatorIntroText.change(bundle: bundle, locale: locale)
            Button(action: change) {
                Text(verbatim: changeTitle)
            }
            .buttonStyle(SecondaryChipButtonStyle())
            .fixedSize()
            .help(Text(verbatim: CoordinatorIntroText.changeHelp(bundle: bundle, locale: locale)))
            .accessibilityLabel(Text(verbatim: changeTitle))
            .accessibilityIdentifier(AccessibilityID.change)
        }
    }

    private var buttons: some View {
        HStack {
            Spacer()
            let cancelTitle = CoordinatorIntroText.cancel(bundle: bundle, locale: locale)
            let startTitle = CoordinatorIntroText.start(bundle: bundle, locale: locale)
            Button(role: .cancel, action: cancel) {
                Text(verbatim: cancelTitle)
            }
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel(Text(verbatim: cancelTitle))
            .accessibilityIdentifier(AccessibilityID.cancel)
            Button(action: start) {
                Text(verbatim: startTitle)
            }
            .keyboardShortcut(.defaultAction)
            .focused($isStartFocused)
            .accessibilityLabel(Text(verbatim: startTitle))
            .accessibilityIdentifier(AccessibilityID.start)
        }
    }

    /// Identifiers the hosted tests find the sheet's parts by (not user-facing).
    enum AccessibilityID {
        static let folder = "coordinator.intro.folder"
        static let change = "coordinator.intro.change"
        static let cancel = "coordinator.intro.cancel"
        static let start = "coordinator.intro.start"
    }
}
