import CoreKit
import Foundation
import Observation

/// The app-wide look the user chose: theme, light/dark appearance, terminal theme and terminal font.
///
/// Built once by the composition root and shared by every window (and the Settings window): a change here re-renders
/// every window through its observation, and every terminal panel observing it re-applies its theme and font. Values
/// are read from the store once, at init, and written through to it on every change.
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

    var terminalTheme: TerminalThemeChoice {
        didSet { store.set(terminalTheme, for: AppSettings.terminalTheme) }
    }

    /// The terminal font family; `nil` means the monospaced system font.
    var terminalFontName: String? {
        didSet { store.set(terminalFontName, for: AppSettings.terminalFontName) }
    }

    /// The terminal font size in points; a value outside `Limits.minTerminalFontSize ... maxTerminalFontSize` is
    /// clamped before it is kept and stored.
    var terminalFontSize: Double {
        get { clampedTerminalFontSize }
        set {
            clampedTerminalFontSize = Self.clampedFontSize(newValue)
            store.set(clampedTerminalFontSize, for: AppSettings.terminalFontSize)
        }
    }

    /// The storage behind `terminalFontSize` (observed; always in range).
    private var clampedTerminalFontSize: Double

    @ObservationIgnored private let store: any SettingsStore
    @ObservationIgnored private let appearanceApplier: any AppAppearanceApplying

    /// Reads every value from `store` and applies the stored appearance app-wide at once (launch).
    init(store: any SettingsStore, appearanceApplier: any AppAppearanceApplying) {
        self.store = store
        self.appearanceApplier = appearanceApplier
        appTheme = store.value(for: AppSettings.appTheme)
        appearance = store.value(for: AppSettings.appearance)
        terminalTheme = store.value(for: AppSettings.terminalTheme)
        terminalFontName = store.value(for: AppSettings.terminalFontName)
        clampedTerminalFontSize = Self.clampedFontSize(store.value(for: AppSettings.terminalFontSize))
        appearanceApplier.apply(appearance)
    }

    /// The theme whose terminal palette the terminals use: the app theme while "Match app theme" is chosen.
    var effectiveTerminalTheme: ThemeID {
        terminalTheme.resolved(appTheme: appTheme)
    }

    /// The font family the terminals use: the chosen one, or the monospaced system font's.
    var resolvedTerminalFontName: String {
        terminalFontName ?? TerminalConfigurationFactory.systemMonospacedFontName(size: terminalFontSize)
    }

    private static func clampedFontSize(_ size: Double) -> Double {
        min(max(size, Limits.minTerminalFontSize), Limits.maxTerminalFontSize)
    }
}
