import Foundation

/// The string tables of one language: the `.lproj` bundle inside `base` that matches a locale's language. Strings
/// built in code (`String(localized:bundle:locale:)`) need it to follow SwiftUI's `\.locale` (renders, previews); the
/// `locale` argument alone formats values but does not pick the table.
enum LocalizedBundle {
    /// The `.lproj` of `locale`'s language in `base` (e.g. `vi.lproj`); `base` itself when it has none, so the
    /// system's language choice applies.
    static func bundle(for locale: Locale, in base: Bundle = .main) -> Bundle {
        guard let language = locale.language.languageCode?.identifier,
              let path = base.path(forResource: language, ofType: "lproj"),
              let bundle = Bundle(path: path)
        else {
            return base
        }
        return bundle
    }
}
