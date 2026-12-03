import Foundation

/// Keyboard focus of the editor, moving between tabs (strip clicks, Show Next / Previous Tab) and opening a file at
/// a position.
///
/// Focus comes from EditorKit (`CodeEditorView`'s focus callback, fed by the window's first responder), reported
/// per tab like the terminal's: a late "lost focus" from the editor of a tab that was switched away never clears the
/// focus of the editor now shown. Clicking a tab, switching tabs by keyboard and closing the active tab with ⌘W give
/// the newly shown editor keyboard focus.
extension EditorTabsViewModel {
    /// Whether the active tab's editor has keyboard focus: routes ⌘W to the tab and enables Show Next / Previous
    /// Tab. `false` when the focused editor belongs to a tab no longer active (or closed).
    var isEditorFocused: Bool {
        guard let focusedEditorTabID else {
            return false
        }
        return focusedEditorTabID == activeTabID
    }

    /// The editor of tab `tabID` gained (`true`) or lost (`false`) keyboard focus.
    func updateEditorFocus(tabID: UUID, isFocused: Bool) {
        if isFocused {
            focusedEditorTabID = tabID
        } else if focusedEditorTabID == tabID {
            focusedEditorTabID = nil
        }
    }

    /// A click on tab `id` in the strip: activates it and gives its editor keyboard focus.
    func selectFromStrip(_ id: UUID) async {
        await activate(id)
        focusActiveEditor()
    }

    /// Show Next Tab: the tab after the active one (the first after the last; the first when none is active).
    func selectNextTab() async {
        await selectTab(offset: 1)
    }

    /// Show Previous Tab: the tab before the active one (the last before the first; the last when none is active).
    func selectPreviousTab() async {
        await selectTab(offset: -1)
    }

    /// Keep Open (tab menu) or a double click on the tab: the preview tab becomes permanent.
    func keepOpen(_ id: UUID) {
        if tab(withID: id)?.pin() == true {
            persist()
        }
    }

    /// The selection was cleared (e.g. its file was trashed): the tabs stay; without an active tab the project
    /// summary is shown.
    func selectionCleared() async {
        guard activeTab == nil else {
            return
        }
        await detail.show(nil)
    }

    /// Asks the active tab's editor to take keyboard focus (now, or once it is on screen); a terminal tab's terminal
    /// takes it. A tab without text (a notice) has no editor; nothing happens.
    func focusActiveEditor() {
        activeEditor?.document?.buffer.requestFocus()
        activeTab?.diff?.handle.requestFocus()
        if activeTab?.terminal != nil {
            requestTerminalFocus()
        }
    }

    /// How a single click opens a file, read from Settings at each open (a change applies without reopening the
    /// window): the preview tab when "Use preview tab" is on, otherwise a permanent tab.
    var singleClickOpenMode: OpenMode {
        settings.value(for: AppSettings.editorUsesPreviewTab) ? .preview : .permanent
    }

    /// Opens `url` for a single click (tree, Changes list, search result) in `singleClickOpenMode`.
    func openFromSelection(_ url: URL) async {
        await open(url, mode: singleClickOpenMode)
    }

    /// Opens `url` like a selection (`openFromSelection`; its open tab is activated, loading a restored tab), then
    /// selects `length` characters at the 1-based `line` and `column` (characters, not UTF-16 units; clamped to the
    /// text and to the line) and scrolls them into view. A folder or a file without text selects nothing.
    func open(_ url: URL, line: Int, column: Int, length: Int = 0) async {
        await openFromSelection(url)
        guard let tab = activeTab, tab.isShowing(url), let buffer = tab.editor.document?.buffer else {
            return
        }
        buffer.requestSelection(buffer.range(line: line, column: column, length: length))
    }

    private func selectTab(offset: Int) async {
        guard !tabs.isEmpty else {
            return
        }
        let current = activeIndex ?? (offset > 0 ? -1 : tabs.count)
        let next = ((current + offset) % tabs.count + tabs.count) % tabs.count
        await activate(tabs[next].id)
        focusActiveEditor()
    }
}
