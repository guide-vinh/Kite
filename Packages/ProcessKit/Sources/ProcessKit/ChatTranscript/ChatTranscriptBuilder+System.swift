import CoreKit

extension ChatTranscriptBuilder {
    /// A `system` line: compaction boundary, turn duration, local command, information, API error, or another
    /// subtype as a note.
    mutating func consumeSystem(_ context: ChatLineContext) {
        let line = context.line
        let key = context.key
        openText = nil
        switch line.subtype {
        case "compact_boundary":
            let id = "compact:\(key)"
            insert(.compactBoundary(summary: nil), id: id, lineKey: key)
            pendingCompactID = id
        case "turn_duration":
            let kind = ChatSystemNoteKind.turnDuration(milliseconds: line.durationMs ?? 0)
            insert(.systemNote(kind: kind, text: nil), id: "note:\(key)", lineKey: key)
        case "local_command":
            let note = line.content.flatMap(ChatCommandText.note(from:)) ?? (.localCommand, line.content ?? "")
            insert(.systemNote(kind: note.kind, text: note.text), id: "note:\(key)", lineKey: key)
        case "informational":
            insert(.systemNote(kind: .informational, text: line.content), id: "note:\(key)", lineKey: key)
        case "api_error":
            insert(.apiError(text: line.content ?? ""), id: "error:\(key)", lineKey: key)
        default:
            let kind = ChatSystemNoteKind.other(subtype: line.subtype ?? "")
            insert(.systemNote(kind: kind, text: line.content), id: "note:\(key)", lineKey: key)
        }
    }

    /// The summary Claude Code continues from after a compaction: it fills the newest boundary still without one,
    /// else (the boundary is before the read start) it is a boundary of its own.
    mutating func attachCompactSummary(_ summary: String, lineKey: String) {
        if let id = pendingCompactID, item(id) != nil {
            update(id) { $0 = .compactBoundary(summary: summary) }
            pendingCompactID = nil
            return
        }
        insert(.compactBoundary(summary: summary), id: "compact:\(lineKey)", lineKey: lineKey)
    }

    /// `custom-title` (set by the user) wins over `ai-title` and the older `summary` record.
    mutating func consumeTitle(_ line: ClaudeChatLine) {
        let before = title
        switch line.type {
        case "custom-title":
            customTitle = line.customTitle ?? customTitle
        case "ai-title":
            aiTitle = line.aiTitle ?? aiTitle
        case "summary":
            aiTitle = line.summary ?? aiTitle
        default:
            return
        }
        if title != before {
            recorder.titleChanged = true
        }
    }
}
