import CoreKit
import Foundation

/// Remote Control from Claude Code's `sessions/<pid>.json` (RCRESUME2, FR-TERM-108; ADR 2026-12-16
/// resume-keeps-remote-control-from-the-process-arguments, addendum). The file is Claude Code's internal, undocumented
/// format, so only two keys are looked at and their shape is checked: a non-empty string `bridgeSessionId` means Remote
/// Control is on, a non-empty string `name` is the session's name. Any other shape of those keys counts as absent;
/// every other key is ignored. Pure: no file access, nothing logged.
enum ClaudeSessionRemoteControlParser {
    static let bridgeKey = "bridgeSessionId"
    static let nameKey = "name"

    /// `nil` when `data` is not a JSON object (junk, a half-written file); the arguments are the fallback then.
    static func remoteControl(in data: Data) -> AgentSessionRemoteControl? {
        // `try?`: a file that is not JSON is the "unknown shape" case, answered `nil` like a missing file.
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        let bridge = object[bridgeKey] as? String
        return AgentSessionRemoteControl(isOn: !(bridge ?? "").isEmpty, name: object[nameKey] as? String)
    }
}
