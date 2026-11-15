import EditorKit
import SwiftUI

/// The Find in Files popup's bottom pane: a header with the selected match's file (real icon, name, folder) and line,
/// then the read-only lines around the match on the editor's background (`FindPreviewCode`), or a notice (no
/// selection, not text, too large, not previewed, changed, unreadable). Colours are the app theme's editor palette
/// (`EditorPaletteMapping`), so the preview looks like the editor.
struct FindPreviewPane: View {
    let preview: FindPreviewViewModel
    let icons: FileIconStore
    let style: FindPreviewTextStyle
    /// Whether the results list has a line to select (the "Select a result" notice shows only then, UX2-33).
    var hasResults = true
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.locale) private var locale

    var body: some View {
        let syntax = EditorPaletteMapping.palette(theme: palette.theme, colorScheme: colorScheme)
        VStack(spacing: 0) {
            switch preview.state {
            case let .excerpt(excerpt):
                header(excerpt)
                Divider()
                FindPreviewCode(excerpt: excerpt, syntax: syntax, style: style)
            case let .notice(notice):
                Text(verbatim: notice.isShown(hasResults: hasResults) ? notice.text() : "")
                    .uiFont(Typography.callout)
                    .foregroundStyle(palette.secondaryLabel)
                    .multilineTextAlignment(.center)
                    .padding(scale.length(Layout.spacingXLarge))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(palette.cardBackground)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("findPopup.preview.label", tableName: "Search"))
    }

    /// The string tables of the view's language (`\.locale`), so strings built in code follow it (renders, previews).
    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private func header(_ excerpt: FindPreviewExcerpt) -> some View {
        let group = FindPreviewPane.pathParts(excerpt.relativePath)
        return HStack(spacing: scale.length(Layout.rowInnerSpacing)) {
            FileIconView(
                source: .icon(FileIconSource.fileType(ofName: group.name)), size: scale.length(Layout.mediumIconSize),
                store: icons
            )
            Text(verbatim: group.name)
                .uiFont(Typography.popupPreviewFileName)
                .foregroundStyle(palette.label)
                .lineLimit(1)
                .layoutPriority(1)
            Text(verbatim: group.folder)
                .uiFont(Typography.callout)
                .foregroundStyle(palette.secondaryLabel)
                .lineLimit(1)
                .truncationMode(.head)
            Spacer(minLength: scale.length(Layout.spacingMedium))
            Text(verbatim: SearchText.previewLine(excerpt.matchLine, bundle: bundle, locale: locale))
                .uiFont(Typography.callout)
                .foregroundStyle(palette.secondaryLabel)
                .lineLimit(1)
                .fixedSize()
        }
        .padding(.horizontal, scale.length(Layout.spacingXLarge))
        .frame(height: scale.length(Layout.findPopupPreviewHeaderHeight))
        .background(palette.cardBackground)
        .help(Text(verbatim: excerpt.relativePath))
    }

    /// The file name and its folder (empty at the project root) of a relative path.
    private static func pathParts(_ relativePath: String) -> (name: String, folder: String) {
        let path = relativePath as NSString
        return (path.lastPathComponent, path.deletingLastPathComponent)
    }
}
