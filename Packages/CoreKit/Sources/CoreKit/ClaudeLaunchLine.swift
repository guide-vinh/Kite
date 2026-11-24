import Foundation

/// The line that starts Claude Code with a session name and extra folders (step 52):
/// `claude --name <name> --add-dir <folder> …`, every value through `ShellWord`. Pure (`ClaudeLaunchLineTests`).
public enum ClaudeLaunchLine {
    /// Claude Code's option for the session name.
    public static let nameOption = "--name"
    /// Claude Code's option for one more folder the session may read.
    public static let addDirectoryOption = "--add-dir"
    private static let separator = " "
    private static let pathSeparator = "/"

    /// `claude`, then `--name <name>` when `ShellWord` can type `name`, then one `--add-dir` per folder whose
    /// path it can type (others are skipped: a control character or a backslash).
    public static func line(name: String?, additionalDirectories: [URL] = []) -> String {
        var words = [AISessionCommand.defaultCommand]
        if let name, let word = ShellWord.quoted(name) {
            words += [nameOption, word]
        }
        for directory in additionalDirectories {
            if let word = ShellWord.quoted(path(of: directory)) {
                words += [addDirectoryOption, word]
            }
        }
        return words.joined(separator: separator)
    }

    /// The folder's path without the trailing `/` a directory URL carries (the root stays `/`).
    private static func path(of directory: URL) -> String {
        let path = directory.path(percentEncoded: false)
        guard path.count > pathSeparator.count, path.hasSuffix(pathSeparator) else {
            return path
        }
        return String(path.dropLast(pathSeparator.count))
    }
}
