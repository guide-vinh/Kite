import EditorKit
import SwiftUI

/// A diff tab's body (git spec §7): the lines, or a state. The lines report keyboard focus per tab like the editor,
/// so ⌘W and Show Next / Previous Tab work, and take ⌥↓ / ⌥↑ and ⌃Tab.
struct DiffTabView: View {
    let viewModel: WorkspaceViewModel
    let tab: EditorTab
    let diff: DiffTabViewModel

    @Environment(\.palette) private var palette
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.uiScale) private var scale
    @Environment(\.keymap) private var keymap

    var body: some View {
        switch diff.content.body {
        case .loading:
            palette.contentBackground
        case .lines:
            lines
        case let state:
            DiffStateView(
                body_: state,
                isFileMissing: tab.showsInfo == false,
                onOpenInFinder: { viewModel.actions.revealInFinder(tab.url) },
                onOpenReadOnly: { viewModel.openPermanently(tab.url) },
                onRetry: { Task { await diff.reload() } }
            )
        }
    }

    private var lines: some View {
        let tabs = viewModel.editorTabs
        let id = tab.id
        return DiffLinesView(
            handle: diff.handle,
            style: tabs.diffViewStyle,
            configuration: DiffConfigurationMapping.configuration(
                theme: palette.theme, colorScheme: colorScheme, scale: scale, appearance: tabs.appearance,
                tabWidth: tabs.settings.value(for: AppSettings.editorTabWidth)
            ),
            keyCommands: EditorTabKeyCommands.commands(for: tabs, keymap: keymap)
                + DiffKeyCommands.commands(for: diff.handle, keymap: keymap)
        ) { isFocused in
            tabs.updateEditorFocus(tabID: id, isFocused: isFocused)
        }
    }
}
