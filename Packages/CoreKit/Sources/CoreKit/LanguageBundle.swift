import Foundation

/// A module's string tables in one locale's language: the `.lproj` inside `base` that matches it (e.g. `vi.lproj`),
/// or `base` itself when there is none, so the system's language choice applies. Kits with their own catalog (e.g.
/// TerminalUI) pass their `Bundle.module`, so an error message follows the view's `\.locale`.
public enum LanguageBundle {
    public static func bundle(for locale: Locale, in base: Bundle) -> Bundle {
        guard let language = locale.language.languageCode?.identifier,
              let path = base.path(forResource: language, ofType: "lproj"),
              let bundle = Bundle(path: path)
        else {
            return base
        }
        return bundle
    }
}
