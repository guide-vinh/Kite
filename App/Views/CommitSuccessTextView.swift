import SwiftUI

/// The success text of the toast (`CommitSuccessFit`), in the view's `\.locale`. Colour comes from the parent; the
/// tooltip and accessibility always have the whole sentence.
struct CommitSuccessTextView: View {
    let success: CommitSuccess
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        CommitSuccessTextLayout(minimumTail: scale.length(Layout.commitSuccessTailMinWidth)) {
            Text(verbatim: success.lead(locale: locale))
                .lineLimit(1)
            Text(verbatim: success.tail(locale: locale))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                .clipped()
        }
        .uiFont(Typography.commitSuccess)
        .help(Text(verbatim: success.text(locale: locale)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: success.text(locale: locale)))
    }
}
