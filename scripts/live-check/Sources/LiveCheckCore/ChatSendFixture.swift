import Foundation

/// LF.chatsend (CHATSEND): the invented Claude Code files the Chat composer check gives the claude stub (a config
/// folder the copy is told to use, with the stub's pid record and a short transcript), the copy's preference it seeds,
/// the message it types and the English texts it looks for (App: Chat.xcstrings, `AppSettings`). Pure
/// (`ChatSendTests`). Neutral texts only; nothing here is a real session.
public enum ChatSendFixture {
    /// The fixture folder under the harness's fixtures (removed and written again by every run of the check).
    public static let folder = "chat-send"
    /// The Claude Code config folder inside it (the copy's `chat.claudeConfigFolderOverride`). No path component
    /// names an agent.
    public static let configFolder = "config"
    /// The project the check opens and its stub's session name (`--name`).
    public static let project = "p1"
    public static let sessionID = "chat-send-0001"
    /// The transcript's project folder (the locator also finds `<sessionId>.jsonl` directly inside any project folder).
    public static let transcriptFolder = "fixture-project"

    // MARK: Copy preference (`AppSettings.claudeConfigFolderOverride`)

    public static let configOverrideKey = "chat.claudeConfigFolderOverride"
    public static let seededKeys = [configOverrideKey]

    /// The preference's stored form: Kite keeps each setting as JSON data (`UserDefaultsSettingsStore`), here a string.
    public static func configOverrideValue(path: String) throws -> Data {
        try JSONEncoder().encode(path)
    }

    // MARK: What the check types

    /// The message's two lines, typed with ⇧↩ between them, then sent with ↩.
    public static let firstLine = "Hello from the Chat"
    public static let secondLine = "second line"
    public static var message: String {
        firstLine + "\n" + secondLine
    }

    // MARK: Texts in the copy (Chat.xcstrings)

    public static let composerLabel = "Message to Claude"
    /// CHATIMAGE: the message sent with a pasted image, the image's thumbnail and remove button as VoiceOver reads
    /// them, and the image: an invented 1×1 PNG.
    public static let imageMessage = "Describe this image"
    public static let pastedImageLabel = "Pasted image 1"
    public static let removeImageButton = "Remove image"
    public static let imagePNG = Data(base64Encoded: imagePNGBase64) ?? Data()
    private static let imagePNGBase64 =
        "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="

    /// Where the copy writes pasted images (the app's `FileManagerChatImageStore.folder`).
    public static func imageFolder(bundleID: String, temporaryDirectory: URL) -> URL {
        temporaryDirectory.appendingPathComponent(bundleID, isDirectory: true)
            .appendingPathComponent("ChatImages", isDirectory: true)
    }

    public static let stopButton = "Stop"
    public static let sendButton = "Send"
    public static let waitingNotice = "Claude is waiting for a choice in the terminal"
    public static let showTerminalButton = "Show Terminal"
    public static let sending = "Sending…"
    /// The transcript's first prompt and answer (shown in the Chat before anything is typed).
    public static let earlierPrompt = "Summarise the fixture project"
    public static let earlierAnswer = "The fixture project holds one README."

    // MARK: Files

    /// The session's states the check writes into the pid record (Claude Code's `status` / `waitingFor`).
    public enum Status: Sendable, Equatable {
        case idle
        case busy
        case waitingForPermission
    }

    /// `sessions/<pid>.json`: the fields Kite reads (`ClaudePidRecord`), `startedAt` in epoch milliseconds.
    public static func pidRecord(pid: Int32, startedAt: Date, cwd: String, status: Status) throws -> Data {
        var record: [String: Any] = [
            "pid": Int(pid), "sessionId": sessionID, "cwd": cwd,
            "startedAt": Int64((startedAt.timeIntervalSince1970 * millisecondsPerSecond).rounded()),
        ]
        switch status {
        case .idle: record["status"] = "idle"
        case .busy: record["status"] = "busy"
        case .waitingForPermission:
            record["status"] = "waiting"
            record["waitingFor"] = "permission prompt"
        }
        return try JSONSerialization.data(withJSONObject: record, options: [.sortedKeys])
    }

    /// The transcript's lines: the earlier prompt and its answer; with `sent`, also the composer's message as Claude
    /// Code records a submitted prompt.
    public static func transcript(sent: Bool) throws -> Data {
        var entries: [[String: Any]] = [
            user(uuid: "u1", parent: nil, text: earlierPrompt),
            assistant(uuid: "a1", parent: "u1", text: earlierAnswer),
        ]
        if sent {
            entries.append(user(uuid: "u2", parent: "a1", text: message))
        }
        let lines = try entries.map { entry in
            try JSONSerialization.data(withJSONObject: entry, options: [.sortedKeys]) + Data("\n".utf8)
        }
        return lines.reduce(Data(), +)
    }

    public static func transcriptPath() -> String {
        "projects/\(transcriptFolder)/\(sessionID).jsonl"
    }

    public static func pidPath(_ pid: Int32) -> String {
        "sessions/\(pid).json"
    }

    private static func user(uuid: String, parent: String?, text: String) -> [String: Any] {
        var entry: [String: Any] = [
            "type": "user", "uuid": uuid, "sessionId": sessionID,
            "message": ["role": "user", "content": text],
        ]
        entry["parentUuid"] = parent
        return entry
    }

    private static func assistant(uuid: String, parent: String, text: String) -> [String: Any] {
        [
            "type": "assistant", "uuid": uuid, "parentUuid": parent, "sessionId": sessionID,
            "message": ["id": "m-\(uuid)", "role": "assistant", "content": [["type": "text", "text": text]]],
        ]
    }

    private static let millisecondsPerSecond: Double = 1000
}
