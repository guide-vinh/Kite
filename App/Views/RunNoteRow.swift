import SwiftUI

/// A Run segment row that is not a task or a problem (step 47): loading, the empty state, a manifest that failed, the
/// shell integration note, a run's summary. Secondary text that wraps (never cut), an optional leading glyph or
/// spinner, an optional link-style action under it (Read Output). Not selectable.
struct RunNoteRow: View {
    let text: Text
    var systemImage: String?
    var tint: Color?
    var showsSpinner = false
    var action: LabeledAction?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.sidebarTypography) private var typography

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.rowInnerSpacing)) {
            leading
                .frame(width: scale.length(Layout.runRowGlyphColumn))
            VStack(alignment: .leading, spacing: scale.length(Layout.runNoteActionGap)) {
                text
                    .font(typography.secondary)
                    .foregroundStyle(palette.secondaryLabel)
                    .lineLimit(nil) // A sidebar list caps rows at one line otherwise; a note wraps, never cut.
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if let action {
                    Button(action: action.perform) {
                        action.title
                            .font(typography.secondary)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(palette.accentText)
                    .disabled(!action.isEnabled)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, scale.length(Layout.runNoteVerticalPadding))
        .frame(maxWidth: .infinity, minHeight: typography.changeRowHeight, alignment: .leading)
        .listRowInsets(Layout.sidebarRowInsets)
        .selectionDisabled()
    }

    @ViewBuilder private var leading: some View {
        if showsSpinner {
            ProgressView()
                .controlSize(.small)
        } else if let systemImage {
            Image(systemName: systemImage)
                .font(typography.secondary)
                .foregroundStyle(tint ?? palette.secondaryLabel)
        } else {
            palette.clear
                .frame(height: 0)
        }
    }
}
