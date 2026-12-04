import CoreKit
import Foundation

/// Builds the child environment for a terminal session. Pure: no process or machine state is read.
///
/// Order: captured shell variables, less another terminal's own (`TerminalEnvironmentKey.isInheritedTerminalVariable`:
/// `TERM_PROGRAM*`, `LC_TERMINAL*`, `ITERM_*`, `KITTY_*`, …; step 50 A10) → `TERM`/`COLORTERM` and, with `program`,
/// `TERM_PROGRAM`/`TERM_PROGRAM_VERSION` (override captured values) →
/// `LANG` from the locale only when missing and macOS has it (or `LC_CTYPE` when it does not) →
/// `overrides` win over everything → the recorder's control variables
/// (`TerminalEnvironmentKey.recorderVariablePrefix`) and the shell integration's own variables are removed, whatever
/// their source, so they never reach the user's shell → with `shellIntegration`, zsh is pointed at the wrapper
/// (`ShellIntegrationLaunch.apply`, brief 49 Peer 1).
enum TerminalEnvironmentBuilder {
    static func variables(
        shellVariables: [String: String],
        overrides: [String: String],
        locale: Locale,
        localeAvailability: POSIXLocaleAvailability,
        shellIntegration: ShellIntegrationLaunch? = nil,
        program: TerminalProgramIdentity? = nil
    ) -> [String: String] {
        var environment = shellVariables.filter { key, _ in !TerminalEnvironmentKey.isInheritedTerminalVariable(key) }
        environment[TerminalEnvironmentKey.term] = TerminalKitDefaults.termName
        environment[TerminalEnvironmentKey.colorTerm] = TerminalKitDefaults.colorTerm
        if let program, !program.name.isEmpty {
            environment[TerminalEnvironmentKey.termProgram] = program.name
            if !program.version.isEmpty {
                environment[TerminalEnvironmentKey.termProgramVersion] = program.version
            }
        }
        if environment[UTF8LocaleVariable.langKey] == nil {
            let variable = UTF8LocaleVariable.resolve(for: locale, availability: localeAvailability)
            if environment[variable.key] == nil {
                environment[variable.key] = variable.value
            }
        }
        environment.merge(overrides) { _, override in override }
        var result = environment.filter { key, _ in
            !key.hasPrefix(TerminalEnvironmentKey.recorderVariablePrefix)
                && !TerminalEnvironmentKey.shellIntegrationVariables.contains(key)
        }
        shellIntegration?.apply(to: &result)
        return result
    }

    /// The same environment in `["KEY=value"]` form (as `execve` takes it), sorted for determinism.
    static func entries(
        shellVariables: [String: String],
        overrides: [String: String],
        locale: Locale,
        localeAvailability: POSIXLocaleAvailability,
        shellIntegration: ShellIntegrationLaunch? = nil,
        program: TerminalProgramIdentity? = nil
    ) -> [String] {
        let environment = variables(
            shellVariables: shellVariables, overrides: overrides, locale: locale,
            localeAvailability: localeAvailability, shellIntegration: shellIntegration, program: program
        )
        return environment.map { $0.key + TerminalKitDefaults.environmentAssignment + $0.value }.sorted()
    }
}
