import EditorKit
import SwiftUI

/// The main area while a text file is open, directly under the editor tab strip (no header row: the file name and
/// unsaved dot are in the tab, the Info button at the strip's trailing end): only when needed, a slim notice bar for a
/// read-only (too large / not writable) or deleted-on-disk file, then the "changed on disk" banner when the disk copy
/// changed under unsaved changes, then the native editor. Colors come from the window's app theme (`\.palette`) in the
/// current appearance (`EditorPaletteMapping`), so the editor follows the theme and light / dark. The editor reports
/// keyboard focus (`onFocusChange`) and handles `keyCommands` while focused.
struct EditorPaneView: View {
    let document: EditorDocument
    let editor: EditorViewModel
    var keyCommands: [EditorKeyCommand] = []
    var onFocusChange: (@MainActor (Bool) -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: 0) {
            if let notice = document.headerNotice {
                BannerView(style: noticeStyle(notice), message: Text(verbatim: notice.message(
                    bundle: LocalizedBundle.bundle(for: locale), locale: locale
                )))
            }
            if document.pendingExternalChange != nil {
                ExternalChangeBannerView(
                    reload: {
                        Task { await editor.reloadFromDisk() }
                    },
                    keepMine: editor.keepMine
                )
            }
            CodeEditorView(
                buffer: document.buffer,
                configuration: configuration,
                keyCommands: keyCommands,
                onFocusChange: onFocusChange
            )
        }
    }

    /// The calm notice bar with the notice's own glyph (deleted on disk, or read-only).
    private func noticeStyle(_ notice: EditorNotice) -> BannerStyle {
        let style = BannerStyle.notice(palette)
        return BannerStyle(
            systemImage: notice == .deletedOnDisk ? SymbolName.deletedOnDisk : SymbolName.readOnly,
            iconColor: style.iconColor,
            textColor: style.textColor,
            background: style.background,
            border: style.border,
            shape: style.shape,
            font: style.font
        )
    }

    private var configuration: EditorConfiguration {
        editor.configuration(
            for: document,
            palette: EditorPaletteMapping.palette(theme: palette.theme, colorScheme: colorScheme)
        )
    }
}
