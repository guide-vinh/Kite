import Foundation

/// The launch arguments of every launch of the copy (`run`, `relaunch`, `explore`, the fresh relaunch after a broken
/// check): the UI language first (English by default: `-AppleLanguages (en) -AppleLocale en_US`, so the English labels
/// the checks look for hold whatever the system language is; the system setting is never changed; Vietnamese only
/// for a check that asks for it), then the appearance's arguments, then the Terms & Conditions' pre-acceptance (TERMS;
/// left out only for a check of the launch dialog), then a check's extra arguments.
public enum LaunchArguments {
    public static let englishUI = UILanguage.english.launchArguments

    public static func build(
        appearance: Appearance,
        language: UILanguage = .english,
        acceptsTerms: Bool = true,
        extra: [String] = []
    ) -> [String] {
        language.launchArguments + appearance.launchArguments + (acceptsTerms ? TermsPreAcceptance.arguments : [])
            + extra
    }
}
