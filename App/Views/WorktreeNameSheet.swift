import SwiftUI

/// The sheet of New AI Session in New Worktree… (G5), styled as the file name sheet (`FileNameSheet`): the title, the
/// branch name field (focused, its text selected), the first name issue as visible text under it, the folder it makes
/// (middle-truncated, the full path in the accessibility value), where it starts from, git's progress or failure, and
/// Cancel (Esc) and Create (Return; disabled while the name has an issue or git works).
struct WorktreeNameSheet: View {
    let prompt: WorktreeNamePromptViewModel
    let cancel: () -> Void

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.spacingLarge)) {
            Text(verbatim: WorktreeSheetText.title(bundle: bundle, locale: locale))
                .uiFont(Typography.headline)
                .foregroundStyle(palette.label)
            VStack(alignment: .leading, spacing: scale.length(Layout.spacingXSmall)) {
                WorktreeNameField(prompt: prompt, submit: create)
                if let issue = prompt.issueMessage {
                    message(issue)
                        .accessibilityIdentifier(AccessibilityID.issue)
                }
            }
            facts
            status
            buttons
        }
        .padding(scale.length(Layout.spacingXLarge))
        .frame(width: scale.length(Layout.worktreeSheetWidth))
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private var facts: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.spacingXXSmall)) {
            let path = WorktreeRemovalText.display(prompt.folder)
            HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.spacingXSmall)) {
                Text(verbatim: WorktreeSheetText.folderLabel(bundle: bundle, locale: locale))
                    .foregroundStyle(palette.secondaryLabel)
                Text(verbatim: path)
                    .foregroundStyle(palette.label)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: WorktreeSheetText.folderLabel(bundle: bundle, locale: locale)))
            .accessibilityValue(Text(verbatim: prompt.folder.path(percentEncoded: false)))
            .accessibilityIdentifier(AccessibilityID.folder)
            Text(verbatim: WorktreeSheetText.origin(prompt.origin, bundle: bundle, locale: locale))
                .foregroundStyle(palette.secondaryLabel)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .uiFont(Typography.callout)
    }

    @ViewBuilder private var status: some View {
        if prompt.isCreating {
            HStack(spacing: scale.length(Layout.spacingMedium)) {
                ProgressView()
                    .controlSize(.small)
                Text(verbatim: WorktreeSheetText.creating(bundle: bundle, locale: locale))
                    .uiFont(Typography.callout)
                    .foregroundStyle(palette.secondaryLabel)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(AccessibilityID.progress)
        } else if let failure = prompt.failureMessage {
            VStack(alignment: .leading, spacing: scale.length(Layout.spacingXSmall)) {
                message(failure)
                if let detail = prompt.failureDetail {
                    Text(verbatim: detail)
                        .uiFont(Typography.monoSmall)
                        .foregroundStyle(palette.secondaryLabel)
                        .lineLimit(Limits.worktreeFailureDetailLines)
                        .textSelection(.enabled)
                }
            }
            .accessibilityIdentifier(AccessibilityID.failure)
        }
    }

    private func message(_ text: String) -> some View {
        Text(verbatim: text)
            .uiFont(Typography.callout)
            .foregroundStyle(palette.systemRed)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var buttons: some View {
        HStack {
            Spacer()
            Button(role: .cancel, action: cancel) {
                Text(verbatim: WorktreeSheetText.cancel(bundle: bundle, locale: locale))
            }
            .keyboardShortcut(.cancelAction)
            .disabled(prompt.isCreating)
            Button(action: create) {
                Text(verbatim: WorktreeSheetText.create(bundle: bundle, locale: locale))
            }
            .keyboardShortcut(.defaultAction)
            .disabled(!prompt.canCreate)
            .accessibilityIdentifier(AccessibilityID.create)
        }
    }

    private func create() {
        Task { await prompt.create() }
    }

    /// Identifiers the hosted tests find the sheet's parts by (not user-facing).
    enum AccessibilityID {
        static let field = "worktree.sheet.field"
        static let issue = "worktree.sheet.issue"
        static let folder = "worktree.sheet.folder"
        static let progress = "worktree.sheet.progress"
        static let failure = "worktree.sheet.failure"
        static let create = "worktree.sheet.create"
    }
}
