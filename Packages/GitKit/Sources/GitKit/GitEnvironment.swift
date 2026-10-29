import CoreKit

/// Builds the environment for git child processes from the resolved shell environment.
/// The result is never logged.
enum GitEnvironment {
    static let terminalPromptVariable = "GIT_TERMINAL_PROMPT"
    static let terminalPromptDisabled = "0"
    static let localeVariable = "LC_ALL"
    static let localeC = "C"
    static let optionalLocksVariable = "GIT_OPTIONAL_LOCKS"
    static let optionalLocksDisabled = "0"

    /// Variables that would make git operate on a different repository than the folder it runs in.
    static let repositoryRedirectingVariables = [
        "GIT_DIR",
        "GIT_WORK_TREE",
        "GIT_INDEX_FILE",
        "GIT_COMMON_DIR",
        "GIT_OBJECT_DIRECTORY",
        "GIT_NAMESPACE",
    ]

    /// - Parameter readOnly: `true` for commands that only read (adds `GIT_OPTIONAL_LOCKS=0`,
    ///   so a background `git status` never takes the index lock the user's own git commands need).
    static func variables(from environment: ShellEnvironment, readOnly: Bool) -> [String: String] {
        var variables = environment.variables
        for name in repositoryRedirectingVariables {
            variables.removeValue(forKey: name)
        }
        variables[terminalPromptVariable] = terminalPromptDisabled
        variables[localeVariable] = localeC
        if readOnly {
            variables[optionalLocksVariable] = optionalLocksDisabled
        }
        return variables
    }
}
