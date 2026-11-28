import AppKit
import SwiftUI

/// The failure card above the field (git spec §6): `ErrorBannerBackground`, the title, the identity hint or the error's
/// sentence, then git's output exactly as it came in SF Mono 11 on `ContentBackground`, scrolling past 8 lines with a
/// fade while more sits below; "Edit message", "Copy output" and ×.
struct CommitFailureCardView: View {
    /// The scroller, for where the box is in it.
    private nonisolated static let scrollerSpace = "commitFailureScroller"

    let failure: CommitFailure
    /// The output's height limits (`CommitAreaFit`).
    let maxOutputHeight: (_ minimum: CGFloat, _ limit: CGFloat) -> CGFloat
    let onOutputHeightChange: (CGFloat) -> Void
    let edit: () -> Void
    let copy: () -> Void
    let dismiss: () -> Void
    /// The sentence over the output, with its gap: the 8 lines of output come on top of it.
    @State private var messageHeight: CGFloat = 0
    @State private var fade = CommitOutputFade()
    @Environment(\.commitOutputFadeProbe) private var fadeProbe
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.commitFailureSpacing)) {
            header
            if failure.message != nil || failure.visibleOutput != nil {
                details
            }
            links
        }
        .padding(scale.length(Layout.commitFailurePadding))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            palette.errorBannerBackground,
            in: RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
        )
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.commitFailureDismissGap)) {
            HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.commitLineGap)) {
                Image(systemName: SymbolName.commitFailure)
                    .uiFont(Typography.commitFailureGlyph)
                    .foregroundStyle(palette.asset(.statusDeletedText))
                    .accessibilityHidden(true)
                Text(verbatim: failure.title.text(locale: locale))
                    .uiFont(Typography.commitFailureTitle)
                    .foregroundStyle(palette.label)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading) // With a `Spacer` it wrapped where it fits.
            }
            Button(action: dismiss) {
                Image(systemName: SymbolName.commitDismiss)
                    .uiFont(Typography.commitFailureLink)
                    .foregroundStyle(palette.secondaryLabel)
            }
            .buttonStyle(.plain)
            .help(Text("git.commit.hook.dismiss", tableName: "Git"))
            .accessibilityLabel(Text("git.commit.hook.dismiss", tableName: "Git"))
            .commitControlProbe(.failureDismiss)
        }
    }

    /// The sentence and the output scroll together: in a short window even the sentence must not push the area out.
    private var details: some View {
        PopupCardScroller(
            maxHeight: maxOutputHeight(
                height(lines: Limits.hookOutputMinimumLines), messageHeight + height(lines: Limits.hookOutputLines)
            ),
            onHeightChange: {
                onOutputHeightChange($0)
                fade.viewport = $0
            }
        ) {
            VStack(alignment: .leading, spacing: scale.length(Layout.commitFailureSpacing)) {
                if let message = failure.message?.text(locale: locale) {
                    Text(verbatim: message)
                        .uiFont(Typography.commitFailureMessage)
                        .foregroundStyle(palette.label)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .popupHeightChange { messageHeight = $0 + scale.length(Layout.commitFailureSpacing) }
                }
                if let output = failure.visibleOutput {
                    outputBox(output)
                }
            }
        }
        .coordinateSpace(.named(Self.scrollerSpace))
        .overlay(alignment: .bottom) {
            CommitOutputFadeView(height: fadeHeight)
        }
        .onChange(of: fadeHeight, initial: true) { fadeProbe?.placed(height: fadeHeight) }
    }

    private var fadeHeight: CGFloat {
        guard failure.visibleOutput != nil else { return 0 }
        return fade.height(
            limit: scale.length(Layout.commitOutputFadeHeight), slack: Layout.commitOutputFadeEndSlack
        )
    }

    private func outputBox(_ output: String) -> some View {
        Text(verbatim: output)
            .uiFont(Typography.branchRawOutput)
            .foregroundStyle(palette.label)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(scale.length(Layout.commitOutputPadding))
            .background(
                palette.contentBackground,
                in: RoundedRectangle(cornerRadius: Layout.Radius.crumb, style: .continuous)
            )
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.scrollerSpace)) } action: {
                fade.boxTop = $0.minY
                fade.boxBottom = $0.maxY
            }
    }

    /// `lines` of the output with the box's padding.
    private func height(lines: Int) -> CGFloat {
        let size = scale.textSize(Typography.branchRawOutput.size)
        let lineHeight = NSLayoutManager().defaultLineHeight(
            for: .monospacedSystemFont(ofSize: size, weight: .regular)
        )
        return lineHeight * CGFloat(lines) + 2 * scale.length(Layout.commitOutputPadding)
    }

    /// One row, or two in a narrow sidebar: a link never truncates.
    private var links: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: scale.length(Layout.commitFailureLinkGap)) {
                linkList
            }
            VStack(alignment: .leading, spacing: scale.length(Layout.commitFailureSpacing)) {
                linkList
            }
        }
    }

    @ViewBuilder private var linkList: some View {
        link("git.commit.hook.edit", action: edit)
            .commitControlProbe(.failureEdit)
        if failure.output != nil {
            link("git.commit.hook.copy", action: copy)
        }
    }

    private func link(_ key: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(key, tableName: "Git")
                .uiFont(Typography.commitFailureLink)
                .foregroundStyle(palette.accentText)
                .lineLimit(1)
        }
        .buttonStyle(.plain)
    }
}
