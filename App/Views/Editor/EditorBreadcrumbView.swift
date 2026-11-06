import SwiftUI

/// The editor's path bar under the tab band (Floating Glass spec §2, handoff 4): 24 pt on the editor surface with a
/// `Separator` hairline at its bottom, the active file's crumbs (`Breadcrumb.segments`) separated by
/// `chevron.compact.right` 9 pt. Crumbs are 11.5 pt: the folders in `SecondaryLabel`, the file in `Label` at medium
/// weight. It shows the path only (no crumb actions); a long path truncates the middle crumbs first. Hidden with
/// Settings > Appearance > Show path bar off (`\.showsPathBar`).
struct EditorBreadcrumbView: View {
    let segments: [Breadcrumb.Segment]
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: scale.length(Layout.breadcrumbGap)) {
            ForEach(Array(segments.enumerated()), id: \.offset) { index, segment in
                if index > 0 {
                    Image(systemName: SymbolName.crumbSeparator)
                        .uiFont(Typography.crumbSeparator)
                        .foregroundStyle(palette.secondaryLabel)
                        .opacity(Layout.crumbSeparatorOpacity)
                        .accessibilityHidden(true)
                }
                Text(verbatim: segment.title)
                    .uiFont(Typography.crumb(isLast: segment.isLast))
                    .foregroundStyle(segment.isLast ? palette.label : palette.secondaryLabel)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .layoutPriority(segment.isLast ? 1 : 0) // The file name is the last to shrink.
            }
            Spacer(minLength: 0)
        }
        .dimmedWhenInactive(.breadcrumb)
        .padding(.horizontal, scale.length(Layout.breadcrumbHorizontalInset))
        .frame(height: scale.length(Layout.breadcrumbHeight))
        .background(alignment: .bottom) {
            palette.separator.frame(height: Layout.hairlineWidth)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("editor.breadcrumb.label", tableName: "Editor"))
        .accessibilityValue(Text(verbatim: segments.map(\.title).joined(separator: "/")))
    }
}
