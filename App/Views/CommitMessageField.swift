import SwiftUI

/// The message field (git spec §6): 76 pt with one line, growing with its text to `maxHeight`, on
/// `CommitFieldBackground`; the summary and body (`CommitMessageEditor`), the placeholder and the meta row with the
/// hint, or "Amending a1b2c3d", and the 50/72 counter. The focus ring sits outside the plate.
struct CommitMessageField: View {
    let viewModel: CommitViewModel
    /// The most the field may take in its panel (`CommitAreaFit`).
    let maxHeight: CGFloat
    let onHeightChange: (CGFloat) -> Void
    let escape: () -> Bool
    @State private var contentHeight: CGFloat = 0
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
    }

    private var wantedHeight: CGFloat {
        contentHeight + scale.length(Layout.commitMetaHeight)
    }

    private var height: CGFloat {
        min(max(wantedHeight, scale.length(Layout.commitFieldMinHeight)), maxHeight)
    }

    /// Only a message taller than the field gets a scroller. A legacy scroller takes width, so the text rewraps when
    /// it comes and goes; offered whenever it merely might be needed, it came and went with each rewrap and left the
    /// text scrolled, the first line cut at the top.
    private var showsScroller: Bool {
        wantedHeight > maxHeight
    }

    var body: some View {
        VStack(spacing: 0) {
            CommitMessageEditor(
                viewModel: viewModel, draft: viewModel.draft, isEditable: !viewModel.isCommitting,
                wantsFocus: viewModel.wantsFieldFocus, showsScroller: showsScroller, theme: palette.theme,
                onContentHeight: { contentHeight = $0 }, escape: escape
            )
            .overlay(alignment: .topLeading) {
                placeholder
            }
            CommitMetaRow(viewModel: viewModel)
                .padding(.bottom, scale.length(Layout.commitMetaBottomPadding))
                .frame(minHeight: scale.length(Layout.commitMetaHeight), alignment: .bottom)
        }
        .padding(.horizontal, scale.length(Layout.commitFieldHorizontalPadding))
        .frame(height: height)
        .background(palette.asset(.commitFieldBackground), in: shape)
        .overlay {
            shape.strokeBorder(palette.separator, lineWidth: Layout.hairlineWidth)
        }
        .overlay {
            if viewModel.isFieldFocused {
                shape
                    .inset(by: -Layout.commitFieldFocusRingWidth / 2)
                    .stroke(palette.asset(.accentColor), lineWidth: Layout.commitFieldFocusRingWidth)
                    .allowsHitTesting(false)
            }
        }
        .popupHeightChange(onHeightChange)
    }

    @ViewBuilder private var placeholder: some View {
        if viewModel.draft.isEmpty {
            Text(verbatim: GitCommitText.placeholder())
                .uiFont(Typography.commitSummary)
                .foregroundStyle(palette.secondaryLabel.opacity(Layout.commitPlaceholderOpacity))
                .padding(.top, scale.length(Layout.commitFieldTopPadding))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
