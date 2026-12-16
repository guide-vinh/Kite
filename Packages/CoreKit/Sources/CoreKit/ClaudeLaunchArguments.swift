import Foundation

/// Reads `AgentLaunchOptions` from a Claude Code process's arguments (RCRESUME, FR-TERM-108; ADR 2026-12-16
/// resume-keeps-remote-control-from-the-process-arguments). Pure (`ClaudeLaunchArgumentsTests`).
///
/// It reads the two options the way Claude Code's own parser does: `--remote-control [name]` takes the next argument as
/// its name when that one does not start with `-`; `--add-dir <directories...>` takes every next argument up to one
/// that starts with `-`. Both also take `--option=value`, and `--` ends the options. A relative folder is read against
/// `workingDirectory` (the tab's folder), and dropped without one. Every other argument (a prompt, another option's
/// value) is passed over and never kept.
public enum ClaudeLaunchArguments {
    /// Claude Code's option that starts the session with Remote Control, optionally named.
    public static let remoteControlOption = "--remote-control"
    private static let optionPrefix = "-"
    private static let valueSeparator = "="
    private static let endOfOptions = "--"
    private static let pathSeparator = "/"

    /// The options `arguments` (the process's `argv`, the program first) start a session with.
    public static func options(in arguments: [String], workingDirectory: URL?) -> AgentLaunchOptions {
        var remoteControl = false
        var name: String?
        var directories: [URL] = []
        var index = 1 // `argv[0]` is the program.
        while index < arguments.count, arguments[index] != endOfOptions {
            let word = arguments[index]
            index += 1
            if word == remoteControlOption {
                remoteControl = true
                name = nil
                if index < arguments.count, isValue(arguments[index]) {
                    name = arguments[index]
                    index += 1
                }
            } else if let value = inlineValue(of: remoteControlOption, in: word) {
                remoteControl = true
                name = value
            } else if word == ClaudeLaunchLine.addDirectoryOption {
                while index < arguments.count, isValue(arguments[index]) {
                    directories += folder(arguments[index], workingDirectory: workingDirectory).map { [$0] } ?? []
                    index += 1
                }
            } else if let value = inlineValue(of: ClaudeLaunchLine.addDirectoryOption, in: word) {
                directories += folder(value, workingDirectory: workingDirectory).map { [$0] } ?? []
            }
        }
        return AgentLaunchOptions(
            remoteControl: remoteControl, remoteControlName: name, additionalDirectories: directories
        )
    }

    /// Whether `word` is an option's value, not the next option.
    private static func isValue(_ word: String) -> Bool {
        !word.hasPrefix(optionPrefix)
    }

    /// The value of `--option=value`; `nil` for any other word.
    private static func inlineValue(of option: String, in word: String) -> String? {
        let prefix = option + valueSeparator
        return word.hasPrefix(prefix) ? String(word.dropFirst(prefix.count)) : nil
    }

    /// `path` as an absolute folder: as is when absolute, else against `workingDirectory`; `nil` when empty or relative
    /// without a working directory.
    private static func folder(_ path: String, workingDirectory: URL?) -> URL? {
        guard !path.isEmpty else {
            return nil
        }
        if path.hasPrefix(pathSeparator) {
            return URL(filePath: path, directoryHint: .isDirectory).standardizedFileURL
        }
        return workingDirectory?.appending(path: path, directoryHint: .isDirectory).standardizedFileURL
    }
}
