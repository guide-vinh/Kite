import SwiftUI

/// The notice lines over "This session" or "Against <base>" (FR-GIT-22, G5-C): what the list compares and what it may
/// get wrong, each with its full text as help where it has one.
struct ChangesNoticeLines: View {
    let notices: [SessionChangesNotice]

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        ForEach(notices, id: \.self) { notice in
            Label {
                Text(verbatim: notice.text(bundle: LocalizedBundle.bundle(for: locale), locale: locale))
            } icon: {
                Image(systemName: SymbolName.notice)
            }
            .uiFont(Typography.changeNothingStaged)
            .foregroundStyle(palette.secondaryLabel)
            .lineLimit(2)
            .help(Text(verbatim: notice.help(bundle: LocalizedBundle.bundle(for: locale), locale: locale) ?? ""))
            .padding(.leading, Layout.sidebarListContentInset) // The icon on the rows' letter column.
            .padding(.trailing, scale.length(Layout.sidebarNavigatorInset))
            .padding(.bottom, scale.length(Layout.spacingXSmall))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
