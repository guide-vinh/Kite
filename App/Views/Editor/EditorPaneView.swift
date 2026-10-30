import EditorKit
import SwiftUI

/// The main area while a text file is open: the slim header, the "changed on disk" banner when the disk copy changed
/// under unsaved changes, then the native editor. Colors come from the current appearance's theme
/// (`EditorPaletteMapping`), so the editor follows light / dark.
struct EditorPaneView: View {
    let document: EditorDocument
    let editor: EditorViewModel
    /// The Get Info content of the selection (the header's Info popover).
    let detail: FileDetailContent
    let icons: FileIconStore

    @Environment(\.colorScheme) private var colorScheme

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
            CodeEditorView(buffer: document.buffer, configuration: configuration)
        }
    }

    private var configuration: EditorConfiguration {
        editor.configuration(for: document, palette: EditorPaletteMapping.palette(for: colorScheme))
    }
}
