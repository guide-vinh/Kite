import Darwin
import Foundation

/// The recorder's whole run (`kite-statusline <records folder> <shell> <text encoding>
/// <user command at launch>`): reads the JSON,
/// records the two rate limit windows, and hands over to the user's status line as the settings files name it now.
/// Whatever fails on the way, the user's command still runs with the same input.
public enum StatusLineRecorder {
    /// Answers the app's question whether this recorder runs on this Mac.
    public static let checkOption = "--check"
    private static let configVariable = "CLAUDE_CONFIG_DIR"
    private static let homeVariable = "HOME"
    private static let absolutePathPrefix = "/"
    private static let argumentCount = 5
    private static let readChunk = 64 * 1024

    /// Returns the exit status when no command takes over.
    public static func run(arguments: [String], environment: [String: String]) -> Int32 {
        if arguments.dropFirst() == [checkOption] {
            return EXIT_SUCCESS
        }
        guard arguments.count == argumentCount else {
            return EXIT_FAILURE
        }
        let input = standardInput()
        // `try?`: input Kite cannot decode records nothing, and goes to the user's command unchanged.
        let decoded = try? JSONDecoder().decode(StatusLineInput.self, from: input)
        if let limits = decoded?.rateLimits {
            UsageRecordFolder(url: URL(filePath: arguments[1], directoryHint: .isDirectory))
                .record(limits, process: getppid(), now: Date())
        }
        guard let command = userCommand(decoded, atLaunch: arguments[4], environment: environment) else {
            return EXIT_SUCCESS // None configured: no output, so no status line.
        }
        StatusLineHandover.run(command, shell: arguments[2], textEncoding: arguments[3], input: input)
        return EXIT_FAILURE
    }

    /// The user's command now; the one at launch when the settings files cannot be read (one may be half written).
    private static func userCommand(
        _ input: StatusLineInput?, atLaunch: String, environment: [String: String]
    ) -> String? {
        let home = folder(environment[homeVariable]) ?? FileManager.default.homeDirectoryForCurrentUser
        let config = folder(environment[configVariable])
            ?? home.appending(path: StatusLineSettingsFiles.folderName, directoryHint: .isDirectory)
        let launchCommand = atLaunch.isEmpty ? nil : atLaunch
        guard let project = folder(input?.workspace?.projectDirectory) else {
            return launchCommand
        }
        let files = StatusLineSettingsFiles(project: project, configDirectory: config, homeDirectory: home)
        switch StatusLineResolver.resolve(files) {
        case .notConfigured: return nil
        case let .configured(configuration): return configuration.command
        case .unreadable: return launchCommand
        }
    }

    private static func folder(_ path: String?) -> URL? {
        guard let path, path.hasPrefix(absolutePathPrefix) else {
            return nil
        }
        return URL(filePath: path, directoryHint: .isDirectory)
    }

    private static func standardInput() -> Data {
        var data = Data()
        var chunk = [UInt8](repeating: 0, count: readChunk)
        while true {
            let count = read(STDIN_FILENO, &chunk, readChunk)
            if count > 0 {
                data.append(contentsOf: chunk[0 ..< count])
            } else if count == 0 || errno != EINTR {
                return data
            }
        }
    }
}
