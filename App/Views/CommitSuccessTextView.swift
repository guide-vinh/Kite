import SwiftUI

/// The success text of the line and the toast (`CommitSuccessFit`). Colour comes from the parent; the tooltip and
/// accessibility always have the whole sentence.
struct CommitSuccessTextView: View {
    let success: CommitSuccess
    @Environment(\.uiScale) private var scale

    var body: some View {
        CommitSuccessTextLayout(minimumTail: scale.length(Layout.commitSuccessTailMinWidth)) {
            Text(verbatim: success.lead)
                .lineLimit(1)
            Text(verbatim: success.tail)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                .clipped()
        }
        .uiFont(Typography.commitSuccess)
        .help(Text(verbatim: success.text))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: success.text))
    }
}
