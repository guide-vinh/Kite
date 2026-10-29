import SwiftUI

/// Main area content: the open project's name and full path (selectable).
struct ProjectSummaryView: View {
    let name: String
    let path: String

    var body: some View {
        VStack(spacing: Layout.projectSummarySpacing) {
            Text(verbatim: name)
                .font(.title)
            Text(verbatim: path)
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .textSelection(.enabled)
        .multilineTextAlignment(.center)
        .padding(Layout.panePadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
    }
}
