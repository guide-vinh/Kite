import CoreKit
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
                if let issue = prompt.issueMessage(locale: locale) {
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
            if let folder = prompt.folder {
                folderLine(folder)
            }
            Text(verbatim: WorktreeSheetText.origin(prompt.origin, bundle: bundle, locale: locale))
                .foregroundStyle(palette.secondaryLabel)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .uiFont(Typography.callout)
    }

    /// Only for a usable name (`prompt.folder` is `nil` otherwise): the folder the service creates.
    private func folderLine(_ folder: URL) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.spacingXSmall)) {
            Text(verbatim: WorktreeSheetText.folderLabel(bundle: bundle, locale: locale))
                .foregroundStyle(palette.secondaryLabel)
            Text(verbatim: WorktreeRemovalText.display(folder))
                .foregroundStyle(palette.label)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: WorktreeSheetText.folderLabel(bundle: bundle, locale: locale)))
        .accessibilityValue(Text(verbatim: folder.path(percentEncoded: false)))
        .accessibilityIdentifier(AccessibilityID.folder)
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
        } else if let failure = prompt.failure?.message(locale: locale) {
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

    /// The name issue or git's failure: a warning glyph (labelled for accessibility, so colour never carries the error
    /// alone), then the text in `secondaryLabel` (`systemRed` as text on the sheet fell under 4.5:1 in light mode).
    private func message(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.spacingXSmall)) {
            Image(systemName: SymbolName.error)
                .foregroundStyle(palette.systemRed)
                .accessibilityLabel(Text(verbatim: WorktreeSheetText.problem(bundle: bundle, locale: locale)))
            Text(verbatim: text)
                .foregroundStyle(palette.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
        .uiFont(Typography.callout)
        .accessibilityElement(children: .combine)
    }

    private var buttons: some View {
        HStack {
            Spacer()
            let cancelTitle = WorktreeSheetText.cancel(bundle: bundle, locale: locale)
            let createTitle = WorktreeSheetText.create(bundle: bundle, locale: locale)
            Button(role: .cancel, action: cancel) {
                Text(verbatim: cancelTitle)
            }
            .keyboardShortcut(.cancelAction)
            .disabled(prompt.isCreating)
            .accessibilityLabel(Text(verbatim: cancelTitle))
            .accessibilityIdentifier(AccessibilityID.cancel)
            Button(action: create) {
                Text(verbatim: createTitle)
            }
            .keyboardShortcut(.defaultAction)
            .disabled(!prompt.canCreate)
            .accessibilityLabel(Text(verbatim: createTitle))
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
        static let cancel = "worktree.sheet.cancel"
        static let create = "worktree.sheet.create"
    }
}
