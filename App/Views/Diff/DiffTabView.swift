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
    @Environment(\.locale) private var locale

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
                + DiffKeyCommands.commands(for: diff.handle, keymap: keymap, onHunkKey: hunkKey)
        ) { isFocused in
            tabs.updateEditorFocus(tabID: id, isFocused: isFocused)
        }
        .task(id: accessoryInputs) {
            installHunkAccessories()
        }
    }

    /// The handle holds the factory and the diff holds the handle: the chips reach the diff weakly.
    private func installHunkAccessories() {
        let model = diff
        model.handle.hunkAccessories = HunkHeaderAccessoryFactory(
            actions: accessoryInputs.actions, count: accessoryInputs.count, palette: palette, scale: scale,
            locale: locale
        ) { [weak model] action, index in
            model?.performHunk(action, at: index)
            // A chip is part of the diff: after its click the keyboard is in the lines, so ⌥S / ⌥↓ act next.
            model?.handle.requestFocus()
        }.make()
    }

    /// What the hunk headers' chips depend on: they are made again when one changes.
    private var accessoryInputs: HunkAccessoryInputs {
        HunkAccessoryInputs(
            actions: diff.hunkActions, count: diff.hunkCount, theme: palette.theme, scale: scale,
            locale: locale.identifier, colorScheme: colorScheme
        )
    }

    /// ⌥S / ⌥⌫ on the current hunk; `nil` when this diff's hunks have no actions.
    private var hunkKey: (@MainActor @Sendable (DiffHunkKey) -> Void)? {
        guard !diff.hunkActions.isEmpty else {
            return nil
        }
        let model = diff
        return { [weak model] key in
            model?.performHunkKey(key)
        }
    }
}
