import Foundation

/// What a Claude Code session was started with that its resume must type again (RCRESUME, FR-TERM-108): Remote
/// Control on or off, its optional name, and the `--add-dir` folders. Read from the running process's own arguments
/// (`ClaudeLaunchArguments`), kept in the tab's record, typed by `AgentResumeLine`. Nothing else of the arguments is
/// kept (no prompt, no other option).
public struct AgentLaunchOptions: Sendable, Equatable {
    /// Whether the session ran with `--remote-control`.
    public let remoteControl: Bool
    /// The value given to `--remote-control`, when one was; always `nil` without Remote Control.
    public let remoteControlName: String?
    /// The `--add-dir` folders, absolute, in the order given (duplicates dropped).
    public let additionalDirectories: [URL]

    public init(remoteControl: Bool = false, remoteControlName: String? = nil, additionalDirectories: [URL] = []) {
        self.remoteControl = remoteControl
        self.remoteControlName = remoteControl ? remoteControlName.flatMap { $0.isEmpty ? nil : $0 } : nil
        var seen: Set<URL> = []
        self.additionalDirectories = additionalDirectories.filter { seen.insert($0.standardizedFileURL).inserted }
    }

    /// No Remote Control and no folder: the plain `claude --resume <id>`.
    public static let none = AgentLaunchOptions()

    /// Whether there is nothing to type again.
    public var isEmpty: Bool {
        !remoteControl && additionalDirectories.isEmpty
    }

    /// These options with only the folders `keep` accepts (the resume drops folders that are gone).
    public func keepingDirectories(where keep: (URL) -> Bool) -> AgentLaunchOptions {
        AgentLaunchOptions(
            remoteControl: remoteControl, remoteControlName: remoteControlName,
            additionalDirectories: additionalDirectories.filter(keep)
        )
    }

    /// These options with what the session's pid file says (RCRESUME2): Remote Control is on when the arguments or
    /// the file say so; the name is the arguments' one, else the file's. `nil` (no file read) changes nothing.
    public func adding(_ session: AgentSessionRemoteControl?) -> AgentLaunchOptions {
        guard let session, session.isOn else {
            return self
        }
        return AgentLaunchOptions(
            remoteControl: true, remoteControlName: remoteControl ? remoteControlName ?? session.name : session.name,
            additionalDirectories: additionalDirectories
        )
    }
}
