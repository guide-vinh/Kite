import SwiftUI

/// Send to Coordinator…'s sheet (G9), styled as the worktree sheet (`WorktreeNameSheet`): the title; what the button
/// does, saying that Kite does not press Return; the exact line it types into the coordinator's prompt; the optional
/// note (it has the keyboard: the user opened the sheet); the file's path and its whole text as it will be written
/// (it follows the note); then Cancel (Esc) and Save and Type Line. The confirm button has no key, so typing in the
/// note never sends; it waits for the changed files and works once.
struct HubHandoffSheet: View {
    @Bindable var draft: HubHandoffDraft
    let cancel: () -> Void
    let send: () -> Void

    @FocusState private var isNoteFocused: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.spacingLarge)) {
            Text(verbatim: HubHandoffText.title(bundle: bundle, locale: locale))
                .uiFont(Typography.headline)
                .foregroundStyle(palette.label)
            Text(verbatim: HubHandoffText.explanation(bundle: bundle, locale: locale))
                .uiFont(Typography.callout)
                .foregroundStyle(palette.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
            section(HubHandoffText.lineLabel(bundle: bundle, locale: locale)) {
                monospaced(draft.line, identifier: AccessibilityID.line)
                    .modifier(boxed)
            }
            section(HubHandoffText.noteLabel(bundle: bundle, locale: locale)) {
                note
            }
            section(HubHandoffText.fileLabel(bundle: bundle, locale: locale)) {
                fileHeader
                // The frame is outside the scroll view, so a long file scrolls inside a closed box.
                ScrollView(.vertical) {
                    monospaced(draft.fileText, identifier: AccessibilityID.file)
                }
                .frame(maxHeight: scale.length(Layout.hubHandoffPreviewMaxHeight))
                .fixedSize(horizontal: false, vertical: true)
                .modifier(boxed)
            }
            buttons
        }
        .padding(scale.length(Layout.spacingXLarge))
        .frame(width: scale.length(Layout.hubHandoffSheetWidth))
        .onAppear {
            isNoteFocused = true
        }
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private func section(_ label: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.spacingXSmall)) {
            Text(verbatim: label)
                .uiFont(Typography.callout)
                .foregroundStyle(palette.secondaryLabel)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }

    /// Monospaced, selectable text, padded inside its box.
    private func monospaced(_ text: String, identifier: String) -> some View {
        Text(verbatim: text)
            .uiFont(Typography.monoSmall)
            .foregroundStyle(palette.label)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(scale.length(Layout.hubHandoffBoxPadding))
            .accessibilityIdentifier(identifier)
    }

    /// The card colour with a hairline edge, readable in light and dark.
    private var boxed: HubHandoffBox {
        HubHandoffBox(palette: palette)
    }

    private var note: some View {
        TextField(text: $draft.note, axis: .vertical) {
            Text(verbatim: HubHandoffText.notePlaceholder(bundle: bundle, locale: locale))
        }
        .textFieldStyle(.roundedBorder)
        .uiFont(Typography.body)
        .lineLimit(Limits.hubHandoffNoteLines, reservesSpace: true)
        .focused($isNoteFocused)
        .disabled(draft.isSending)
        .accessibilityIdentifier(AccessibilityID.note)
    }

    /// The file's path (middle-truncated; the full path in the accessibility value) and, while the changed files are
    /// read, a small progress row.
    private var fileHeader: some View {
        HStack(spacing: scale.length(Layout.spacingMedium)) {
            Text(verbatim: (draft.file.path(percentEncoded: false) as NSString).abbreviatingWithTildeInPath)
                .uiFont(Typography.callout)
                .foregroundStyle(palette.label)
                .lineLimit(1)
                .truncationMode(.middle)
                .accessibilityValue(Text(verbatim: draft.file.path(percentEncoded: false)))
            if draft.changes.isLoading {
                Spacer(minLength: 0)
                ProgressView()
                    .controlSize(.small)
                Text(verbatim: HubHandoffText.loading(bundle: bundle, locale: locale))
                    .uiFont(Typography.callout)
                    .foregroundStyle(palette.secondaryLabel)
            }
        }
    }

    private var buttons: some View {
        HStack {
            Spacer()
            let cancelTitle = HubHandoffText.cancel(bundle: bundle, locale: locale)
            let sendTitle = HubHandoffText.send(bundle: bundle, locale: locale)
            Button(role: .cancel, action: cancel) {
                Text(verbatim: cancelTitle)
            }
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel(Text(verbatim: cancelTitle))
            .accessibilityIdentifier(AccessibilityID.cancel)
            Button(action: send) {
                Text(verbatim: sendTitle)
            }
            .disabled(!draft.canSend)
            .accessibilityLabel(Text(verbatim: sendTitle))
            .accessibilityIdentifier(AccessibilityID.send)
        }
    }

    /// Identifiers the hosted tests find the sheet's parts by (not user-facing).
    enum AccessibilityID {
        static let line = "handoff.sheet.line"
        static let note = "handoff.sheet.note"
        static let file = "handoff.sheet.file"
        static let cancel = "handoff.sheet.cancel"
        static let send = "handoff.sheet.send"
    }
}
