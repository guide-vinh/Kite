import SwiftUI

/// The switch failed (git spec §3): the same card as a refusal, with git's own output verbatim in SF Mono 11 on
/// `ContentBackground` when there is any, else the error's sentence; only Cancel and Retry.
struct BranchFailedCard: View {
    let target: BranchSwitchTarget
    let message: String
    /// Git's stdout + stderr: shown, never parsed.
    let output: String?
    let scroll: BranchCardScroll
    let cancel: () -> Void
    let retry: () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        BranchCardHeader(
            symbol: SymbolName.branchProblem,
            tint: palette.asset(.statusDeletedText),
            title: BranchPopupText.refusedTitle(target.name, bundle: bundle, locale: locale)
        )
        strip
        BranchCardButtons(cancel: cancel) {
            Button(action: retry) {
                Text("git.branch.retry", tableName: "Git")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }

    private var strip: some View {
        Group {
            if let output {
                outputBox(output)
            } else {
                PopupCardScroller(maxHeight: scroll.maxHeight, onHeightChange: scroll.onHeightChange) {
                    Text(verbatim: message)
                        .uiFont(Typography.branchCardBody)
                        .foregroundStyle(palette.label)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(scale.length(Layout.branchStripPadding))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            palette.errorBannerBackground,
            in: RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
        )
    }

    private func outputBox(_ output: String) -> some View {
        PopupCardScroller(
            maxHeight: min(scale.length(Layout.branchOutputMaxHeight), scroll.maxHeight),
            onHeightChange: scroll.onHeightChange
        ) {
            Text(verbatim: output.trimmingCharacters(in: .whitespacesAndNewlines))
                .uiFont(Typography.branchRawOutput)
                .foregroundStyle(palette.label)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(scale.length(Layout.branchOutputPadding))
        }
        .background(
            palette.contentBackground,
            in: RoundedRectangle(cornerRadius: Layout.Radius.crumb, style: .continuous)
        )
    }

    /// The `.lproj` of the view's `\.locale`: the sentences follow it, not the process's language.
    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }
}
