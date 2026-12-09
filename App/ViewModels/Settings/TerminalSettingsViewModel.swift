import CoreKit
import Foundation
import Observation

/// Settings > Terminal: the terminal theme, font family and size, over the shared `AppearanceSettingsViewModel` (so
/// every change reaches every open terminal at once), plus the installed monospaced families for the font picker.
@MainActor
@Observable
final class TerminalSettingsViewModel {
    /// The shared settings model every window and terminal observes.
    let appearance: AppearanceSettingsViewModel

    /// The installed monospaced families; empty until `loadFonts()`.
    private(set) var families: [TerminalFontFamily] = []

    @ObservationIgnored private let fontLister: any MonospacedFontListing
    @ObservationIgnored private var hasLoadedFonts = false

    init(appearance: AppearanceSettingsViewModel, fontLister: any MonospacedFontListing) {
        self.appearance = appearance
        self.fontLister = fontLister
    }

    /// Lists the installed monospaced families once (when the Terminal tab first appears).
    func loadFonts() {
        guard !hasLoadedFonts else {
            return
        }
        hasLoadedFonts = true
        families = fontLister.monospacedFamilies()
    }

    /// The terminal theme choice ("Match app theme" or a theme).
    var themeChoice: TerminalThemeChoice {
        get { appearance.terminalTheme }
        set { appearance.terminalTheme = newValue }
    }

    /// The options of the font picker (system monospaced first; the stored font is always one of them).
    var fontOptions: [TerminalFontOption] {
        TerminalFontOption.options(families: families, storedFontName: appearance.terminalFontName)
    }

    /// The stored font name; `nil` is the system monospaced font.
    var fontName: String? {
        get { appearance.terminalFontName }
        set { appearance.terminalFontName = newValue }
    }

    /// The font size in points (the settings model clamps it to the `Limits` font size range).
    var fontSize: Double {
        get { appearance.terminalFontSize }
        set { appearance.terminalFontSize = newValue }
    }

    /// The cursor shape every terminal draws (Settings → Terminal → Cursor).
    var cursorShape: TerminalCursorShape {
        get { appearance.terminalCursorShape }
        set { appearance.terminalCursorShape = newValue }
    }

    /// Whether the cursor blinks.
    var cursorBlinks: Bool {
        get { appearance.terminalCursorBlinks }
        set { appearance.terminalCursorBlinks = newValue }
    }

    /// The choices of the cursor shape control, in display order.
    var cursorShapeChoices: [TerminalCursorShape] {
        TerminalCursorShape.allCases
    }

    /// The range of the size stepper.
    var fontSizeRange: ClosedRange<Double> {
        Limits.codeFontSizeRange
    }

    /// The size as shown next to the stepper: at most one decimal, in `locale` (e.g. "12.5", "12,5", "13").
    func fontSizeText(locale: Locale) -> String {
        FontSizeText.text(fontSize, locale: locale)
    }

    /// The theme whose terminal colours the preview (and every terminal) uses.
    var previewTheme: ThemeID {
        appearance.effectiveTerminalTheme
    }

    /// The font family the preview (and every terminal) uses.
    var previewFontName: String {
        appearance.resolvedTerminalFontName
    }
}
