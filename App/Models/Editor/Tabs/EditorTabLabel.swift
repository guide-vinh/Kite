import Foundation

/// The texts of an editor tab beyond its file name: the VoiceOver label and the tooltip. Pure.
enum EditorTabLabel {
    /// "<name>, preview" for the preview tab, "<name>, edited" with unsaved changes, otherwise the name. (A preview
    /// tab is pinned by its first edit, so the two never apply together; edited wins.) With a folder hint
    /// (`EditorTabFolderHint`), the name is "<name>, in <folder>".
    static func accessibilityLabel(
        fileName: String,
        folderHint: String? = nil,
        isPreview: Bool,
        isDirty: Bool,
        bundle: Bundle = .main,
        locale: Locale = .current
    ) -> String {
        let fileName = named(fileName, folderHint: folderHint, bundle: bundle, locale: locale)
        if isDirty {
            return String(
                localized: "editor.tab.accessibility.edited",
                defaultValue: "\(fileName), edited",
                table: "Editor", bundle: bundle, locale: locale
            )
        }
        if isPreview {
            return String(
                localized: "editor.tab.accessibility.preview",
                defaultValue: "\(fileName), preview",
                table: "Editor", bundle: bundle, locale: locale
            )
        }
        return fileName
    }

    /// "<name>, in <folder>" when the tab shows a folder hint, otherwise the name.
    static func named(
        _ fileName: String, folderHint: String?, bundle: Bundle = .main, locale: Locale = .current
    ) -> String {
        guard let folderHint else {
            return fileName
        }
        return String(
            localized: "editor.tab.accessibility.folder",
            defaultValue: "\(fileName), in \(folderHint)",
            table: "Editor", bundle: bundle, locale: locale
        )
    }

    /// The tooltip: the path relative to the project root, or the absolute path for a file outside it.
    static func help(for url: URL, projectRoot: URL) -> String {
        ProjectRelativePath.text(of: url, root: projectRoot) ?? ProjectRelativePath.absoluteText(of: url)
    }
}
