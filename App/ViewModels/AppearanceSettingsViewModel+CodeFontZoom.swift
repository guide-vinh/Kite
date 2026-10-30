/// View > Bigger / Smaller / Actual Size: both code font sizes at once (`CodeFontZoom`), written through the clamped,
/// persisted properties, so every open editor and terminal in every window follows.
extension AppearanceSettingsViewModel {
    /// The editor and terminal sizes as one value.
    var codeFontSizes: CodeFontSizes {
        get { CodeFontSizes(editor: editorFontSize, terminal: terminalFontSize) }
        set {
            editorFontSize = newValue.editor
            terminalFontSize = newValue.terminal
        }
    }

    /// View > Bigger is enabled.
    var canMakeCodeFontBigger: Bool {
        CodeFontZoom.canMakeBigger(codeFontSizes)
    }

    /// View > Smaller is enabled.
    var canMakeCodeFontSmaller: Bool {
        CodeFontZoom.canMakeSmaller(codeFontSizes)
    }

    /// Both sizes are their defaults (View > Actual Size is disabled).
    var isCodeFontActualSize: Bool {
        CodeFontZoom.isActualSize(codeFontSizes)
    }

    /// View > Bigger: does nothing at the limit (the menu item is disabled there).
    func makeCodeFontBigger() {
        guard canMakeCodeFontBigger else {
            return
        }
        codeFontSizes = CodeFontZoom.bigger(codeFontSizes)
    }

    /// View > Smaller: does nothing at the limit (the menu item is disabled there).
    func makeCodeFontSmaller() {
        guard canMakeCodeFontSmaller else {
            return
        }
        codeFontSizes = CodeFontZoom.smaller(codeFontSizes)
    }

    /// View > Actual Size: each size back to its own default (stored, so the editor size no longer follows the
    /// terminal's stored size).
    func resetCodeFontSize() {
        codeFontSizes = CodeFontZoom.actualSize()
    }
}
