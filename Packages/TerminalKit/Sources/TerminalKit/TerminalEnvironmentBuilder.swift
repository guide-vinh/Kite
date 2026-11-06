import Foundation

/// Builds the child environment for a terminal session. Pure: no process or machine state is read.
///
/// Order: captured shell variables → `TERM`/`COLORTERM` (override captured values) →
/// `LANG` from the locale only when missing (or `LC_CTYPE` when the locale has no region) →
/// `overrides` win over everything → the recorder's control variables (`TerminalEnvironmentKey.recorderVariablePrefix`)
/// are removed, whatever their source, so they never reach the user's shell.
enum TerminalEnvironmentBuilder {
    static func variables(
        shellVariables: [String: String],
        overrides: [String: String],
        locale: Locale
    ) -> [String: String] {
        var environment = shellVariables
        environment[TerminalEnvironmentKey.term] = TerminalKitDefaults.termName
        environment[TerminalEnvironmentKey.colorTerm] = TerminalKitDefaults.colorTerm
        if environment[TerminalEnvironmentKey.lang] == nil {
            if let lang = posixLocaleName(for: locale) {
                environment[TerminalEnvironmentKey.lang] = lang
            } else if environment[TerminalEnvironmentKey.characterType] == nil {
                environment[TerminalEnvironmentKey.characterType] = TerminalKitDefaults.fallbackCharacterType
            }
        }
        environment.merge(overrides) { _, override in override }
        return environment.filter { !$0.key.hasPrefix(TerminalEnvironmentKey.recorderVariablePrefix) }
    }

    /// The same environment in SwiftTerm's `["KEY=value"]` form, sorted for determinism.
    static func entries(
        shellVariables: [String: String],
        overrides: [String: String],
        locale: Locale
    ) -> [String] {
        variables(shellVariables: shellVariables, overrides: overrides, locale: locale)
            .map { $0.key + TerminalKitDefaults.environmentAssignment + $0.value }
            .sorted()
    }

    /// `ll_RR.UTF-8`, or `nil` when the locale has no language or no two-letter country region
    /// (e.g. `en_001` "World" is not a POSIX locale name). Never invents a region.
    static func posixLocaleName(for locale: Locale) -> String? {
        guard let language = locale.language.languageCode?.identifier,
              let region = locale.region?.identifier, isCountryCode(region)
        else {
            return nil
        }
        return language + TerminalKitDefaults.localeSeparator + region + TerminalKitDefaults.localeEncodingSuffix
    }

    /// ISO 3166-1 alpha-2: exactly two ASCII letters.
    private static func isCountryCode(_ region: String) -> Bool {
        region.count == TerminalKitDefaults.countryCodeLength
            && region.unicodeScalars.allSatisfy { $0.isASCII && CharacterSet.letters.contains($0) }
    }
}
