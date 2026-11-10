/// View > Bigger / Smaller / Actual Size: the code font sizes of a `CodeFontZoomTarget` (`CodeFontZoom`; the menu
/// passes the key window's focus, the property forms target both), written through the clamped, persisted properties,
/// so every open editor and terminal in every window follows. Both sizes are always written, the untargeted one with
/// its unchanged value: an editor size never edited follows the stored terminal size at the next launch
/// (`AppSettings.editorFontSize` migration), so a terminal-only zoom must store it, or the editor would grow too.
extension AppearanceSettingsViewModel {
    /// The editor and terminal sizes as one value.
    var codeFontSizes: CodeFontSizes {
        get { CodeFontSizes(editor: editorFontSize, terminal: terminalFontSize) }
        set {
            editorFontSize = newValue.editor
            terminalFontSize = newValue.terminal
        }
    }

    /// View > Bigger is enabled for both sizes.
    var canMakeCodeFontBigger: Bool {
        canMakeCodeFontBigger(for: .both)
    }

    /// View > Smaller is enabled for both sizes.
    var canMakeCodeFontSmaller: Bool {
        canMakeCodeFontSmaller(for: .both)
    }

    /// Both sizes are their defaults.
    var isCodeFontActualSize: Bool {
        isCodeFontActualSize(for: .both)
    }

    /// View > Bigger is enabled for `target`.
    func canMakeCodeFontBigger(for target: CodeFontZoomTarget) -> Bool {
        CodeFontZoom.canMakeBigger(codeFontSizes, target: target)
    }

    /// View > Smaller is enabled for `target`.
    func canMakeCodeFontSmaller(for target: CodeFontZoomTarget) -> Bool {
        CodeFontZoom.canMakeSmaller(codeFontSizes, target: target)
    }

    /// `target`'s sizes are their defaults (View > Actual Size is disabled).
    func isCodeFontActualSize(for target: CodeFontZoomTarget) -> Bool {
        CodeFontZoom.isActualSize(codeFontSizes, target: target)
    }

    /// View > Bigger for `target`: does nothing at the limit (the menu item is disabled there).
    func makeCodeFontBigger(for target: CodeFontZoomTarget = .both) {
        guard canMakeCodeFontBigger(for: target) else {
            return
        }
        codeFontSizes = CodeFontZoom.bigger(codeFontSizes, target: target)
    }

    /// View > Smaller for `target`: does nothing at the limit (the menu item is disabled there).
    func makeCodeFontSmaller(for target: CodeFontZoomTarget = .both) {
        guard canMakeCodeFontSmaller(for: target) else {
            return
        }
        codeFontSizes = CodeFontZoom.smaller(codeFontSizes, target: target)
    }

    /// View > Actual Size for `target`: each targeted size back to its own default.
    func resetCodeFontSize(for target: CodeFontZoomTarget = .both) {
        codeFontSizes = CodeFontZoom.actualSize(codeFontSizes, target: target)
    }
}
