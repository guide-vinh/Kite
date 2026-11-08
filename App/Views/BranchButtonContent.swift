import SwiftUI

/// What the branch button shows (git spec §1): the 11 pt glyph, or a spinner in its place while a switch takes long;
/// the HEAD text (`AccentText` for a branch, `SecondaryLabel` for a sentence), the counts, the merge / rebase sun pill,
/// and the chevron. The name wins the room: `BranchLineFit` says what gives way first. The title cross-fades when the
/// branch changes.
struct BranchButtonContent: View {
    let line: SidebarBranchLine
    let isSwitching: Bool
    @Environment(\.branchLineFitProbe) private var probe
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        ViewThatFits(in: .horizontal) {
            ForEach(line.fits.filter { $0.isAvailable(at: scale) }, id: \.self) { fit in
                content(fit)
            }
        }
        .uiFont(Typography.sidebarBranchLine)
        .lineLimit(1)
        .padding(.leading, scale.length(Layout.branchButtonLeadingPadding))
        .padding(.trailing, scale.length(Layout.branchButtonTrailingPadding))
        .frame(height: scale.length(Layout.branchButtonHeight))
    }

    private func content(_ fit: BranchLineFit) -> some View {
        HStack(spacing: scale.length(Layout.sidebarBranchLineGap)) {
            glyph
            BranchLineTitleSlot(fit: fit, probe: probe) {
                title(fit)
            }
            if fit.showsCounts, let counts = line.counts {
                Text(verbatim: counts)
                    .monospacedDigit()
                    .foregroundStyle(palette.secondaryLabel)
                    .fixedSize()
            }
            if fit.showsPill, let operation = line.operation {
                pill(operation)
            }
            if line.isInteractive {
                Image(systemName: SymbolName.branchChevron)
                    .uiFont(Typography.branchButtonChevron)
                    .foregroundStyle(palette.secondaryLabel)
            }
        }
    }

    /// The phrase is never cut, so a name beside it stays whole. Alone, a branch name truncates in the middle, down to
    /// its floor while something else can still go; a short hash never does.
    @ViewBuilder private func title(_ fit: BranchLineFit) -> some View {
        let parts = line.titleParts
        if fit.showsPhrase {
            titleText(line.title)
        } else if !parts.mayTruncate || fit == .withoutPhrase {
            titleText(parts.name).fixedSize()
        } else if fit.keepsNameFloor {
            BranchNameFloor {
                Text(verbatim: fit == .truncatedCompact ? parts.compactNameFloor : parts.nameFloor).hidden()
                titleText(parts.name).truncationMode(.middle)
            }
        } else {
            titleText(parts.name).truncationMode(.middle)
        }
    }

    private func titleText(_ text: String) -> some View {
        Text(verbatim: text)
            .foregroundStyle(tint)
            .contentTransition(.opacity)
            .animation(Motion.branchTitleFade, value: line.title)
    }

    private var tint: Color {
        line.isAccented ? palette.accentText : palette.secondaryLabel
    }

    @ViewBuilder private var glyph: some View {
        if isSwitching {
            ProgressView()
                .controlSize(.mini)
                .frame(
                    width: scale.length(Layout.sidebarBranchGlyphSize),
                    height: scale.length(Layout.sidebarBranchGlyphSize)
                )
        } else {
            Image(systemName: line.symbolName)
                .uiFont(Typography.sidebarBranchGlyph)
                .foregroundStyle(tint)
        }
    }

    private func pill(_ text: String) -> some View {
        Text(verbatim: text)
            .uiFont(Typography.branchOperationPill)
            .foregroundStyle(palette.sunText)
            .fixedSize()
            .padding(.horizontal, scale.length(Layout.branchOperationPillPadding))
            .frame(height: scale.length(Layout.branchOperationPillHeight))
            .background(palette.sunFill, in: RoundedRectangle(cornerRadius: Layout.Radius.badge, style: .continuous))
    }
}
