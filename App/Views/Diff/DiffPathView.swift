import SwiftUI

/// The path in a diff's header: the crumbs of the file; for a rename "Old.swift → Renamed.swift" as the last crumb. The
/// folders are `SecondaryLabel`, the name `Label` medium (spec §7).
struct DiffPathView: View {
    let segments: [Breadcrumb.Segment]
    /// The rename's source path.
    let renamedFrom: String?
    let showsFolders: Bool
    /// `false`: the path may truncate (the narrowest header).
    let isFixed: Bool

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: scale.length(Layout.breadcrumbGap)) {
            if showsFolders {
                ForEach(Array(segments.dropLast().enumerated()), id: \.offset) { _, segment in
                    Text(verbatim: segment.title)
                        .uiFont(Typography.crumb(isLast: false))
                        .foregroundStyle(palette.secondaryLabel)
                    separator
                }
            }
            if let oldName {
                Text(verbatim: oldName)
                    .uiFont(Typography.crumb(isLast: true))
                    .foregroundStyle(palette.label)
                Image(systemName: SymbolName.diffRenameArrow)
                    .uiFont(Typography.diffRenameArrow)
                    .foregroundStyle(palette.asset(.statusRenamedText))
                    .accessibilityHidden(true)
            }
            if let name = segments.last?.title {
                Text(verbatim: name)
                    .uiFont(Typography.crumb(isLast: true))
                    .foregroundStyle(palette.label)
            }
        }
        .lineLimit(1)
        .truncationMode(.middle)
        .fixedSize(horizontal: isFixed, vertical: false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("editor.breadcrumb.label", tableName: "Editor"))
        .accessibilityValue(Text(verbatim: accessibilityPath))
    }

    private var separator: some View {
        Image(systemName: SymbolName.crumbSeparator)
            .uiFont(Typography.crumbSeparator)
            .foregroundStyle(palette.secondaryLabel)
            .opacity(Layout.crumbSeparatorOpacity)
            .accessibilityHidden(true)
    }

    private var oldName: String? {
        renamedFrom.map { ($0 as NSString).lastPathComponent }
    }

    private var accessibilityPath: String {
        let path = segments.map(\.title).joined(separator: "/")
        return renamedFrom.map { "\($0) → \(path)" } ?? path
    }
}
