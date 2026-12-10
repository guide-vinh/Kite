import CoreKit
import EditorKit
import Observation

/// Settings > Editor and the View menu's Show Whitespace: the editor options every window shares (soft wrap by
/// default, Show Whitespace, auto-close of brackets and quotes, the tab width, the save clean-ups, and the diff tabs'
/// unified or split style). Owned by the shared
/// `AppearanceSettingsViewModel` (`editor`), so a change re-renders every open editor of every window through
/// observation. Values are read from the store once, at init, and written through to it on every change.
@MainActor
@Observable
final class EditorSettingsViewModel {
    /// The soft wrap of a tab that has not been toggled with View > Soft Wrap (`editor.wrapsLines`).
    var wrapsLinesByDefault: Bool {
        didSet { store.set(wrapsLinesByDefault, for: AppSettings.editorWrapsLines) }
    }

    var showsWhitespace: Bool {
        didSet { store.set(showsWhitespace, for: AppSettings.editorShowsWhitespace) }
    }

    var autoClosesBrackets: Bool {
        didSet { store.set(autoClosesBrackets, for: AppSettings.editorAutoClosesBrackets) }
    }

    var trimsTrailingWhitespaceOnSave: Bool {
        didSet { store.set(trimsTrailingWhitespaceOnSave, for: AppSettings.editorTrimsTrailingWhitespaceOnSave) }
    }

    var ensuresFinalNewlineOnSave: Bool {
        didSet { store.set(ensuresFinalNewlineOnSave, for: AppSettings.editorEnsuresFinalNewlineOnSave) }
    }

    /// Columns per tab stop in editors and diffs (`editor.tabWidth`), kept within `Limits.editorTabWidthRange`.
    var tabWidth: Int {
        didSet {
            let clamped = Self.clampedTabWidth(tabWidth)
            guard clamped == tabWidth else {
                tabWidth = clamped
                return
            }
            store.set(tabWidth, for: AppSettings.editorTabWidth)
        }
    }

    /// Unified or split, for every diff tab of every window (`diff.viewStyle`, AUDIT3 DF4).
    var diffViewStyle: DiffViewStyle {
        didSet { store.set(diffViewStyle, for: AppSettings.diffViewStyle) }
    }

    @ObservationIgnored private let store: any SettingsStore

    init(store: any SettingsStore) {
        self.store = store
        wrapsLinesByDefault = store.value(for: AppSettings.editorWrapsLines)
        showsWhitespace = store.value(for: AppSettings.editorShowsWhitespace)
        autoClosesBrackets = store.value(for: AppSettings.editorAutoClosesBrackets)
        trimsTrailingWhitespaceOnSave = store.value(for: AppSettings.editorTrimsTrailingWhitespaceOnSave)
        ensuresFinalNewlineOnSave = store.value(for: AppSettings.editorEnsuresFinalNewlineOnSave)
        tabWidth = Self.clampedTabWidth(store.value(for: AppSettings.editorTabWidth))
        diffViewStyle = store.value(for: AppSettings.diffViewStyle)
    }

    private static func clampedTabWidth(_ width: Int) -> Int {
        min(max(width, Limits.editorTabWidthRange.lowerBound), Limits.editorTabWidthRange.upperBound)
    }

    /// The clean-ups a save applies first.
    var saveCleanup: SaveCleanupOptions {
        SaveCleanupOptions(
            trimsTrailingWhitespace: trimsTrailingWhitespaceOnSave,
            ensuresFinalNewline: ensuresFinalNewlineOnSave
        )
    }
}
