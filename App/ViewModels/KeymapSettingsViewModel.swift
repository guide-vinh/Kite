import CoreKit
import Foundation
import Observation

/// The keymap of the whole app (Settings → Keymap): the chosen preset, persisted in `AppSettings.keymapPreset`, and
/// its `Keymap`. One instance for the app (`AppEnvironment`); every menu command, the ⌘= alias, the editor's and the
/// tree's own key handlers and the shortcut hints read `keymap`, so a new preset reaches every window at once.
///
/// Also the Keymap tab's table: `rows` lists every action with its shortcut in the current preset (plus the fixed
/// system keys), filtered by `searchText`.
@MainActor
@Observable
final class KeymapSettingsViewModel {
    var preset: KeymapPreset {
        didSet {
            guard preset != oldValue else {
                return
            }
            store.set(preset, for: AppSettings.keymapPreset)
            keymap = ShortcutRegistry.keymap(for: preset)
        }
    }

    /// The current preset's shortcuts.
    private(set) var keymap: Keymap

    /// The Keymap tab's search field: matches action names (in the app's language) and shortcut text.
    var searchText = ""

    @ObservationIgnored private let store: any SettingsStore
    @ObservationIgnored private let bundle: Bundle
    @ObservationIgnored private let locale: Locale

    /// - Parameters:
    ///   - bundle: the string table of the action names and shortcut glyphs (a language's `.lproj` in tests).
    ///   - locale: formats the shortcut text.
    init(store: any SettingsStore, bundle: Bundle = .main, locale: Locale = .current) {
        self.store = store
        self.bundle = bundle
        self.locale = locale
        let preset = store.value(for: AppSettings.keymapPreset)
        self.preset = preset
        keymap = ShortcutRegistry.keymap(for: preset)
    }

    /// The table rows of the current preset that match `searchText`, in the language given at init.
    var rows: [KeymapRow] {
        rows(bundle: bundle, locale: locale)
    }

    /// The table rows of the current preset that match `searchText`, with names and glyphs from `bundle` and
    /// shortcut text formatted for `locale`: the Keymap tab passes SwiftUI's `\.locale` and its `.lproj`, so the
    /// table follows the window's language like the rest of Settings.
    func rows(bundle: Bundle, locale: Locale) -> [KeymapRow] {
        KeymapTable.filter(KeymapTable.rows(for: keymap, bundle: bundle, locale: locale), query: searchText)
    }
}
