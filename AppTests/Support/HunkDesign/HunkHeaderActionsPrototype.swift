@testable import Kite
import SwiftUI

/// One hunk header's actions in one design option (HUNKS design renders; not used by the app). `isStaged`: the
/// staged side (Unstage Hunk, no discard). `isFocused`: the hunk under the pointer or with keyboard focus.
struct HunkHeaderActionsPrototype: View {
    let option: HunkDesignOption
    let isStaged: Bool
    let isFocused: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    private var text: HunkDesignText {
        HunkDesignText(locale: locale)
    }

    var body: some View {
        switch option {
        case .trailingChips: chips
        case .focusIcons: icons.opacity(isFocused ? 1 : 0)
        case .inlineLinks: links
        }
    }

    private var chips: some View {
        HStack(spacing: scale.length(HunkDesignLayout.gap)) {
            if !isStaged {
                chip(text.discard, symbol: SymbolName.changeDiscard, tint: palette.asset(.statusDeletedText))
            }
            chip(
                isStaged ? text.unstage : text.stage,
                symbol: isStaged ? SymbolName.changeUnstage : SymbolName.changeStage,
                tint: palette.asset(.accentColor)
            )
        }
    }

    private func chip(_ title: String, symbol: String, tint: Color) -> some View {
        HStack(spacing: scale.length(Layout.diffChipGap)) {
            Image(systemName: symbol)
                .uiFont(Typography.diffChipGlyph)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(verbatim: title)
                .uiFont(Typography.diffControl)
                .foregroundStyle(palette.label)
        }
        .padding(.horizontal, scale.length(Layout.diffChipPadding))
        .frame(height: scale.length(HunkDesignLayout.chipHeight))
        .background {
            ChipPlate(state: isFocused ? .hover : .selected, isSelected: false)
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityAddTraits(.isButton)
    }

    private var icons: some View {
        HStack(spacing: scale.length(Layout.changeActionGap)) {
            ForEach(isStaged ? [GitChangeRowAction.unstage] : [.discard, .stage]) { action in
                Button {} label: {
                    Image(systemName: action.symbol)
                }
                .buttonStyle(GitRowActionButtonStyle(action: action))
                .accessibilityLabel(Text(verbatim: title(action)))
            }
        }
    }

    private var links: some View {
        HStack(spacing: scale.length(HunkDesignLayout.linkGap)) {
            link(isStaged ? text.unstage : text.stage, color: palette.asset(.accentColor))
            if !isStaged {
                Text(verbatim: HunkDesignLayout.linkSeparator)
                    .uiFont(Typography.diffControl)
                    .foregroundStyle(palette.secondaryLabel)
                    .accessibilityHidden(true)
                link(text.discard, color: palette.asset(.statusDeletedText))
            }
        }
        .fixedSize()
    }

    private func link(_ title: String, color: Color) -> some View {
        Text(verbatim: title)
            .uiFont(Typography.diffControl)
            .foregroundStyle(color)
            .underline(isFocused)
            .accessibilityAddTraits(.isButton)
    }

    private func title(_ action: GitChangeRowAction) -> String {
        switch action {
        case .unstage: text.unstage
        case .discard: text.discard
        default: text.stage
        }
    }
}
