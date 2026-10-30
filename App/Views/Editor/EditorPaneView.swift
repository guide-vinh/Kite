import EditorKit
import SwiftUI

/// The main area while a text file is open: the slim header, the "changed on disk" banner when the disk copy changed
/// under unsaved changes, then the native editor. Colors come from the window's app theme (`\.palette`) in the current
/// appearance (`EditorPaletteMapping`), so the editor follows the theme and light / dark. The editor reports keyboard
/// focus (`onFocusChange`) and handles `keyCommands` while focused.
struct EditorPaneView: View {
    let document: EditorDocument
    let editor: EditorViewModel
    /// The Get Info content of the selection (the header's Info popover).
    let detail: FileDetailContent
    let icons: FileIconStore
    var keyCommands: [EditorKeyCommand] = []
    var onFocusChange: (@MainActor (Bool) -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            EditorHeaderView(document: document, detail: detail, icons: icons)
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

    private var configuration: EditorConfiguration {
        editor.configuration(
            for: document,
            palette: EditorPaletteMapping.palette(theme: palette.theme, colorScheme: colorScheme)
        )
    }
}
