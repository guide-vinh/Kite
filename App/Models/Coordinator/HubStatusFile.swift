import Foundation

/// A project's `docs/slp/STATUS.md` read (HUBV2): its `key: value` lines only, bullets (`- `) and bold keys
/// (`**State:**`) allowed, keys in any case; an indented line under one continues its value. Every other line is
/// ignored. The first line of a key wins. Pure (`HubStatusFileTests`).
struct HubStatusFile: Sendable, Equatable {
    var state: String?
    var doing: String?
    var next: String?
    /// `decisions waiting:`; `nil` when absent or "none" (`HubNoneValue`).
    var decision: String?
    var lastUpdate: String?
    /// `direct:`: the user works with this Supervisor directly.
    var direct: String?
    var branch: String?
    var task: String?

    private enum Key {
        case state, doing, next, decision, lastUpdate, direct, branch, task
    }

    /// `- **Key:** value`, `* Key: value`, `Key: value`.
    private static var linePattern: Regex<(Substring, Substring, Substring)> {
        /^[-*+]?\s*(?:\*\*)?([A-Za-z][A-Za-z \-]{0,40}?)(?:\*\*)?\s*:(?:\*\*)?\s*(.*)$/
    }

    private static let bold = "**"
    private static let doneWords = ["done", "xong", "finished", "ended"]
    /// "2026-12-02" or "2026-12-02 10:20", at the start of `last update:`.
    private static var datePattern: Regex<(Substring, Substring, Substring, Substring, Substring?, Substring?)> {
        /^(\d{4})-(\d{2})-(\d{2})(?:[ T](\d{1,2}):(\d{2}))?/
    }

    var stateKind: HubStatusState {
        HubStatusState(state)
    }

    /// Whether a `direct:` line says the user works with this Supervisor now (not "none", not marked done).
    var isDirectActive: Bool {
        guard let direct = direct.flatMap(HubNoneValue.value) else {
            return false
        }
        let text = direct.lowercased()
        return !Self.doneWords.contains(where: text.contains)
    }

    /// `last update:`'s date in `calendar` (its time zone); `nil` when it does not start with one.
    func lastUpdateDate(calendar: Calendar) -> Date? {
        guard let text = lastUpdate, let match = text.prefixMatch(of: Self.datePattern) else {
            return nil
        }
        let output = match.output
        var parts = DateComponents(year: Int(output.1), month: Int(output.2), day: Int(output.3))
        parts.hour = output.4.flatMap { Int($0) } ?? 0
        parts.minute = output.5.flatMap { Int($0) } ?? 0
        return calendar.date(from: parts)
    }

    static func parse(_ text: String) -> HubStatusFile {
        var file = HubStatusFile()
        var current: Key?
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let raw = String(line)
            if let key = current, raw.first?.isWhitespace == true, !raw.trimmingCharacters(in: .whitespaces).isEmpty {
                file.append(raw.trimmingCharacters(in: .whitespaces), to: key)
                continue
            }
            current = nil
            guard let match = raw.trimmingCharacters(in: .whitespaces).wholeMatch(of: linePattern),
                  let key = key(String(match.output.1)), file.value(of: key) == nil
            else {
                continue
            }
            file.set(clean(String(match.output.2)), for: key)
            current = key
        }
        file.decision = file.decision.flatMap(HubNoneValue.value)
        return file
    }

    private static func key(_ name: String) -> Key? {
        let key = HubMarkdownTable.normalized(name)
        switch key {
        case "state", "status": return .state
        case "doing", "current task", "working on": return .doing
        case "next": return .next
        case "last update", "last updated", "updated": return .lastUpdate
        case "direct": return .direct
        case "branch": return .branch
        case "task": return .task
        default: return key.hasPrefix("decisions waiting") || key.hasPrefix("decision waiting") ? .decision : nil
        }
    }

    private static func clean(_ value: String) -> String {
        value.replacingOccurrences(of: bold, with: "").trimmingCharacters(in: .whitespaces)
    }

    private func value(of key: Key) -> String? {
        switch key {
        case .state: state
        case .doing: doing
        case .next: next
        case .decision: decision
        case .lastUpdate: lastUpdate
        case .direct: direct
        case .branch: branch
        case .task: task
        }
    }

    private mutating func set(_ value: String, for key: Key) {
        switch key {
        case .state: state = value
        case .doing: doing = value
        case .next: next = value
        case .decision: decision = value
        case .lastUpdate: lastUpdate = value
        case .direct: direct = value
        case .branch: branch = value
        case .task: task = value
        }
    }

    private mutating func append(_ text: String, to key: Key) {
        let joined = [value(of: key), Self.clean(text)].compactMap(\.self).filter { !$0.isEmpty }.joined(separator: " ")
        set(joined, for: key)
    }
}
