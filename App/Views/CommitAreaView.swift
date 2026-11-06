import SwiftUI

/// The commit area pinned under the Changes list (git spec §6): the failure card, the message field, the Amend toggle
/// and the commit button, then one line: the success text, or why Amend is disabled. It takes what it needs of `room`;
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

    /// In a narrow sidebar the cap goes first, then the button moves under the toggle: neither ever clips.
    private var bar: some View {
        ViewThatFits(in: .horizontal) {
            barRow(showsKeyCap: true)
            barRow(showsKeyCap: false)
            VStack(alignment: .leading, spacing: scale.length(Layout.commitAreaSpacing)) {
                amendToggle
                commitButton(showsKeyCap: false)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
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
    }

    private var amendHint: Text {
        viewModel.amendAvailability == .pushed ? Text("git.commit.amend.pushed", tableName: "Git") : Text(verbatim: "")
    }

    private var line: some View {
        ZStack {
            if let success = viewModel.success {
                CommitSuccessLineView(success: success)
                    .transition(.opacity)
            } else if viewModel.amendAvailability == .pushed {
                Text("git.commit.amend.pushed", tableName: "Git")
                    .uiFont(Typography.commitBarHint)
                    .foregroundStyle(palette.secondaryLabel)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .animation(Motion.commitToast(isShowing: viewModel.success != nil), value: viewModel.success)
    }
}
