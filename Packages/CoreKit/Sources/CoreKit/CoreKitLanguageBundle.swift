import Foundation

/// CoreKit's string tables in one locale's language: the `.lproj` inside `Bundle.module` that matches it (e.g.
/// `vi.lproj`), or `Bundle.module` itself when there is none, so the system's language choice applies. A message built
/// for a view takes the view's `\.locale` through it rather than the process's language (`localizedDescription`).
enum CoreKitLanguageBundle {
    static func bundle(for locale: Locale) -> Bundle {
        guard let language = locale.language.languageCode?.identifier,
              let path = Bundle.module.path(forResource: language, ofType: "lproj"),
              let bundle = Bundle(path: path)
        else {
            return .module
        }
        return bundle
    }
}
