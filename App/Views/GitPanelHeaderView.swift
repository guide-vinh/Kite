import SwiftUI

/// The git panel header: branch (or detached/unborn), ahead/behind, and a merge/rebase notice.
struct GitPanelHeaderView: View {
    let presentation: GitStatusPresentation

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.gitHeaderSpacing) {
            HStack(spacing: Layout.gitHeaderItemSpacing) {
                Label {
                    Text(verbatim: presentation.headTitle)
                        .lineLimit(1)
                        .truncationMode(.middle)
                } icon: {
                    Image(systemName: SymbolName.branch)
                }
                .font(.headline)
                Spacer()
                if let aheadBehind = presentation.aheadBehindText {
                    Text(verbatim: aheadBehind)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            if let notice = presentation.operationNotice {
                Text(verbatim: notice)
                    .font(.caption)
                    .foregroundStyle(Color(nsColor: .systemOrange))
            }
        }
        .textSelection(.enabled)
        .padding(Layout.sidebarControlPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
