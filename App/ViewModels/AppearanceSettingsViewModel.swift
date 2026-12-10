import CoreKit
import Foundation
import Observation

/// The app-wide look the user chose: theme, light/dark appearance, transparency, the path bar, terminal theme, the code
/// fonts
/// (terminal family, editor and terminal sizes), the UI text size and the sidebar text size; and the editor options
/// (`editor`).
///
/// Built once by the composition root and shared by every window (and the Settings window): a change here re-renders
/// every window through its observation, and every terminal panel observing it re-applies its theme, font and cursor.
/// Values are read from the store once, at init, and written through to it on every change.
@MainActor
@Observable
final class AppearanceSettingsViewModel {
    var appTheme: ThemeID {
        didSet { store.set(appTheme, for: AppSettings.appTheme) }
    }

    var appearance: AppearancePreference {
        didSet {
            store.set(appearance, for: AppSettings.appearance)
            appearanceApplier.apply(appearance)
        }
    }

    /// Whether the window's shell is glass; off: the flat theme colours (`ShellGlassStyle`).
    var usesTransparency: Bool {
        didSet { store.set(usesTransparency, for: AppSettings.usesTransparency) }
    }

    /// Whether the editor shows the path bar (breadcrumb) under its tab band.
    var showsPathBar: Bool {
        didSet { store.set(showsPathBar, for: AppSettings.showsPathBar) }
    }

    var terminalTheme: TerminalThemeChoice {
        didSet { store.set(terminalTheme, for: AppSettings.terminalTheme) }
    }

    /// The terminal font family; `nil` means the monospaced system font.
    var terminalFontName: String? {
        didSet { store.set(terminalFontName, for: AppSettings.terminalFontName) }
    }

    /// The terminal font size in points; a value outside `Limits.minCodeFontSize ... maxCodeFontSize` is
    /// clamped before it is kept and stored.
    var terminalFontSize: Double {
        get { clampedTerminalFontSize }
        set {
            clampedTerminalFontSize = Self.clampedFontSize(newValue)
            store.set(clampedTerminalFontSize, for: AppSettings.terminalFontSize)
        }
    }

    /// The editor font size in points, clamped like `terminalFontSize`. Until it is first set, it is the stored
    /// terminal size (`AppSettings.editorFontSize` migration); setting it stores a value.
    var editorFontSize: Double {
        get { clampedEditorFontSize }
        set {
            clampedEditorFontSize = Self.clampedFontSize(newValue)
            store.set(clampedEditorFontSize, for: AppSettings.editorFontSize)
        }
    }

    /// The terminal cursor's shape and blink (Settings → Terminal → Cursor); every open terminal follows them.
    var terminalCursorShape: TerminalCursorShape {
        didSet { store.set(terminalCursorShape, for: AppSettings.terminalCursorShape) }
    }

    var terminalCursorBlinks: Bool {
        didSet { store.set(terminalCursorBlinks, for: AppSettings.terminalCursorBlinks) }
    }

    /// The text size of the sidebar lists and the tab strip labels.
    var sidebarTextSize: SidebarTextSize {
        didSet { store.set(sidebarTextSize, for: AppSettings.sidebarTextSize) }
    }

    /// The text size of the whole interface (`UITextSize`); composes with `sidebarTextSize`.
    var uiTextSize: UITextSize {
        didSet { store.set(uiTextSize, for: AppSettings.uiTextSize) }
    }

    /// The storage behind `terminalFontSize` (observed; always in range).
    private var clampedTerminalFontSize: Double
    /// The storage behind `editorFontSize` (observed; always in range).
    private var clampedEditorFontSize: Double

    /// The editor options (Settings > Editor, View > Show Whitespace), shared the same way.
    let editor: EditorSettingsViewModel

    @ObservationIgnored private let store: any SettingsStore
    @ObservationIgnored private let appearanceApplier: any AppAppearanceApplying

    /// Reads every value from `store` and applies the stored appearance app-wide at once (launch).
    init(store: any SettingsStore, appearanceApplier: any AppAppearanceApplying) {
        self.store = store
        self.appearanceApplier = appearanceApplier
        editor = EditorSettingsViewModel(store: store)
        appTheme = store.value(for: AppSettings.appTheme)
        appearance = store.value(for: AppSettings.appearance)
        usesTransparency = store.value(for: AppSettings.usesTransparency)
        showsPathBar = store.value(for: AppSettings.showsPathBar)
        terminalTheme = store.value(for: AppSettings.terminalTheme)
        terminalFontName = store.value(for: AppSettings.terminalFontName)
        let terminalSize = store.value(for: AppSettings.terminalFontSize)
        clampedTerminalFontSize = Self.clampedFontSize(terminalSize)
        clampedEditorFontSize = Self.clampedFontSize(store.value(for: AppSettings.editorFontSize) ?? terminalSize)
        terminalCursorShape = store.value(for: AppSettings.terminalCursorShape)
        terminalCursorBlinks = store.value(for: AppSettings.terminalCursorBlinks)
        sidebarTextSize = store.value(for: AppSettings.sidebarTextSize)
        uiTextSize = store.value(for: AppSettings.uiTextSize)
        appearanceApplier.apply(appearance)
    }

    /// The editor font size as Settings > Appearance shows it next to its stepper (e.g. "12.5", "12,5", "13").
    func editorFontSizeText(locale: Locale) -> String {
        FontSizeText.text(editorFontSize, locale: locale)
    }

    /// The theme whose terminal palette the terminals use: the app theme while "Match app theme" is chosen.
    var effectiveTerminalTheme: ThemeID {
        terminalTheme.resolved(appTheme: appTheme)
    }

    /// The font family the terminals use: the chosen one, or the monospaced system font's.
    var resolvedTerminalFontName: String {
        terminalFontName ?? TerminalConfigurationFactory.systemMonospacedFontName(size: terminalFontSize)
    }

    /// The cursor every terminal draws.
    var terminalCursor: TerminalCursorSetting {
        TerminalCursorSetting(shape: terminalCursorShape, blinks: terminalCursorBlinks)
    }

    private static func clampedFontSize(_ size: Double) -> Double {
        min(max(size, Limits.minCodeFontSize), Limits.maxCodeFontSize)
    }
}
