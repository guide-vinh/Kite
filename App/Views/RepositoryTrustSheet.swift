import CoreKit
import SwiftUI

/// The trust sheet (GITTRUST): "This repository runs its own code on <action>", why it asks, the hooks and config keys
/// git would run (paths with `~`), what the choice does, and the buttons: Cancel (Esc), "Run Without Repository Hooks"
/// (only when hooks are all it runs) and "Trust and Continue" (Return, the default).
struct RepositoryTrustSheet: View {
    let request: RepositoryTrustRequest
    let trust: () -> Void
    let runWithoutHooks: () -> Void
    let cancel: () -> Void
    /// Abbreviated to `~` in the list (renders pass an invented one).
    var home = FileManager.default.homeDirectoryForCurrentUser

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.spacingLarge)) {
            HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.spacingMedium)) {
                Image(systemName: SymbolName.error)
                    .foregroundStyle(palette.systemRed)
                    .accessibilityHidden(true)
                Text(verbatim: RepositoryTrustText.title(request.action, bundle: bundle, locale: locale))
                    .uiFont(Typography.headline)
                    .foregroundStyle(palette.label)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            Text(verbatim: RepositoryTrustText.message(bundle: bundle, locale: locale))
                .uiFont(Typography.callout)
                .foregroundStyle(palette.label)
                .fixedSize(horizontal: false, vertical: true)
            list
            Text(verbatim: RepositoryTrustText.note(
                offersRunWithoutHooks: request.offersRunWithoutHooks, bundle: bundle, locale: locale
            ))
            .uiFont(Typography.callout)
            .foregroundStyle(palette.secondaryLabel)
            .fixedSize(horizontal: false, vertical: true)
            buttons
        }
        .padding(scale.length(Layout.spacingXLarge))
        .frame(width: scale.length(Layout.repositoryTrustSheetWidth))
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private var list: some View {
        let items = request.report.items
        let shown = items.prefix(Limits.repositoryTrustListedItems)
        return VStack(alignment: .leading, spacing: scale.length(Layout.spacingXSmall)) {
            ForEach(Array(shown.enumerated()), id: \.offset) { _, item in
                Text(verbatim: RepositoryTrustText.item(item, home: home, bundle: bundle, locale: locale))
                    .uiFont(Typography.monoSmall)
                    .foregroundStyle(palette.label)
                    .lineLimit(Limits.repositoryTrustItemLines)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
            }
            if items.count > shown.count {
                Text(verbatim: RepositoryTrustText.more(items.count - shown.count, bundle: bundle, locale: locale))
                    .uiFont(Typography.callout)
                    .foregroundStyle(palette.secondaryLabel)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(scale.length(Layout.spacingMedium))
        .background(
            palette.contentBackground,
            in: RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
                .strokeBorder(palette.separator)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.list)
    }

    /// One row; stacked (default button at the bottom) when a larger text size or a longer language does not fit.
    private var buttons: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                withoutHooksButton
                Spacer()
                cancelButton
                trustButton
            }
            VStack(alignment: .trailing, spacing: scale.length(Layout.spacingMedium)) {
                withoutHooksButton
                HStack {
                    cancelButton
                    trustButton
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    @ViewBuilder private var withoutHooksButton: some View {
        if request.offersRunWithoutHooks {
            let title = RepositoryTrustText.runWithoutHooks(bundle: bundle, locale: locale)
            Button(action: runWithoutHooks) {
                Text(verbatim: title)
            }
            .accessibilityLabel(Text(verbatim: title))
            .accessibilityIdentifier(AccessibilityID.withoutHooks)
        }
    }

    private var cancelButton: some View {
        let title = RepositoryTrustText.cancel(bundle: bundle, locale: locale)
        return Button(role: .cancel, action: cancel) {
            Text(verbatim: title)
        }
        .keyboardShortcut(.cancelAction)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityIdentifier(AccessibilityID.cancel)
    }

    private var trustButton: some View {
        let title = RepositoryTrustText.trust(bundle: bundle, locale: locale)
        return Button(action: trust) {
            Text(verbatim: title)
        }
        .keyboardShortcut(.defaultAction)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityIdentifier(AccessibilityID.trust)
    }

    /// Identifiers the hosted tests find the sheet's parts by (not user-facing).
    enum AccessibilityID {
        static let list = "repositoryTrust.list"
        static let trust = "repositoryTrust.trust"
        static let withoutHooks = "repositoryTrust.withoutHooks"
        static let cancel = "repositoryTrust.cancel"
    }
}
