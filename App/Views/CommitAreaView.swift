import SwiftUI

/// The commit area pinned under the Changes list (git spec §6): the failure card, the message field, the Amend toggle
/// and the commit button, then one line saying why Amend is disabled. It takes what it needs of `room`;
/// past that the field stops growing and the failure output scrolls (`CommitAreaFit`).
struct CommitAreaView: View {
    let viewModel: CommitViewModel
    /// What the panel leaves it (`PopupGeometry.room`).
    let room: CGFloat
    /// Esc in the field: focus the editor.
    let escape: () -> Bool
    @State private var fit = CommitAreaFit()
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale
    @Environment(\.keymap) private var keymap

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(palette.separator)
                .frame(height: Layout.hairlineWidth)
                .padding(.horizontal, scale.length(Layout.commitAreaHorizontalPadding))
            VStack(spacing: scale.length(Layout.commitAreaSpacing)) {
                failureCard
                CommitMessageField(
                    viewModel: viewModel, maxHeight: fieldMaxHeight, onHeightChange: { fit.field = $0 }, escape: escape
                )
                bar
                line
            }
            .padding(.top, scale.length(Layout.commitAreaTopPadding))
            .padding(.horizontal, scale.length(Layout.commitAreaHorizontalPadding))
            .padding(.bottom, scale.length(Layout.commitAreaBottomPadding))
        }
        .fixedSize(horizontal: false, vertical: true)
        .popupHeightChange { fit.content = $0 }
        .background {
            ShortcutKeyCatcher(
                shortcut: keymap.shortcut(for: .commit), isActive: viewModel.isFieldFocused, action: viewModel.commit
            )
        }
    }

    private var fieldMaxHeight: CGFloat {
        fit.fieldMaxHeight(
            room: room,
            minimum: scale.length(Layout.commitFieldMinHeight),
            limit: scale.length(Layout.commitFieldMaxHeight)
        )
    }

    @ViewBuilder private var failureCard: some View {
        if let failure = viewModel.failure {
            CommitFailureCardView(
                failure: failure,
                maxOutputHeight: { fit.outputMaxHeight(room: room, minimum: $0, limit: $1) },
                onOutputHeightChange: { fit.output = $0 },
                edit: viewModel.requestFocus,
                copy: viewModel.copyOutput,
                dismiss: viewModel.dismissFailure
            )
            .onDisappear { fit.output = 0 }
        }
    }

    /// The button keeps its ⌘↩ cap whenever it fits: when the row cannot hold the toggle and the capped button, the
    /// button moves under the toggle with its cap (GITPOLISH: "Sửa commit cuối"; VIPOLISH2: Vietnamese "Commit" with
    /// Amend off). Only when even the stack cannot fit the cap does it go, first on one row, then stacked.
    /// Nothing ever clips.
    private var bar: some View {
        ViewThatFits(in: .horizontal) {
            barRow(showsKeyCap: true)
            barStack(showsKeyCap: true)
            barRow(showsKeyCap: false)
            barStack(showsKeyCap: false)
        }
    }

    private func barStack(showsKeyCap: Bool) -> some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.commitAreaSpacing)) {
            amendToggle
            commitButton(showsKeyCap: showsKeyCap)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private func barRow(showsKeyCap: Bool) -> some View {
        HStack(spacing: scale.length(Layout.commitAreaSpacing)) {
            amendToggle
            Spacer(minLength: 0)
            commitButton(showsKeyCap: showsKeyCap)
        }
    }

    private var amendToggle: some View {
        AmendToggleView(isOn: viewModel.isAmending, isEnabled: viewModel.canToggleAmend, toggle: viewModel.toggleAmend)
            .help(amendHint)
    }

    private func commitButton(showsKeyCap: Bool) -> some View {
        CommitButtonView(
            isAmending: viewModel.isAmending, isCommitting: viewModel.isCommitting, isEnabled: viewModel.canCommit,
            showsKeyCap: showsKeyCap, commit: viewModel.commit
        )
        .help(Text(verbatim: blockerReason ?? ""))
    }

    private var amendHint: Text {
        viewModel.amendAvailability == .pushed ? Text("git.commit.amend.pushed", tableName: "Git") : Text(verbatim: "")
    }

    /// The disabled button's reason (UX2-24), from the view's language.
    private var blockerReason: String? {
        viewModel.blocker?.reason(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    /// Why the button is disabled when the field does not show it (conflicts, nothing staged), else why Amend is.
    /// A commit's success does not touch this line (the toast says it), so the area keeps its height through one.
    private var line: some View {
        ZStack {
            if let blocker = viewModel.blocker, blocker.showsLine, let reason = blockerReason {
                lineText(Text(verbatim: reason))
            } else if viewModel.amendAvailability == .pushed {
                lineText(Text("git.commit.amend.pushed", tableName: "Git"))
            }
        }
    }

    private func lineText(_ text: Text) -> some View {
        text
            .uiFont(Typography.commitBarHint)
            .foregroundStyle(palette.secondaryLabel)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
