import CoreKit
import Foundation

/// Turns transcript lines into chat items, incrementally (design §3): each `append` returns what changed. Pure, no
/// I/O. Assistant lines of one message merge into one turn, tool results update their tool call, images become
/// references, a rewind removes the abandoned branch's items. Bookkeeping lines are skipped before any decode.
struct ChatTranscriptBuilder: Sendable {
    private(set) var items: [ChatItem] = []
    private(set) var stats = ChatTranscriptStats()
    var positions: [ChatItem.ID: Int] = [:]
    var recorder = ChatDeltaRecorder()
    /// Items created by each line (by its key), so a rewind can remove a branch's items.
    var itemsByLine: [String: [ChatItem.ID]] = [:]
    /// Each conversation line's parent (`""` for a root): the `parentUuid` chain.
    var parents: [String: String] = [:]
    /// The newest user or assistant line: the end of the shown branch.
    var leaf: String?
    /// The text item the next text block of the same message is appended to.
    var openText: (messageID: String, itemID: ChatItem.ID)?
    /// The newest compaction boundary still waiting for its summary.
    var pendingCompactID: ChatItem.ID?
    var aiTitle: String?
    var customTitle: String?

    var title: String? {
        customTitle ?? aiTitle
    }

    /// Adds `lines` (in file order) and returns what changed.
    mutating func append(_ lines: [ChatTranscriptLine]) -> ChatTranscriptDelta {
        let decoder = JSONDecoder()
        for line in lines {
            consume(line, decoder: decoder)
        }
        return recorder.finish(items: items, positions: positions, title: title)
    }

    /// Every item as one `reset` delta (the changes recorded so far are dropped: the reset replaces them).
    mutating func resetDelta(truncatedBeforeOffset: Int?) -> ChatTranscriptDelta {
        recorder = ChatDeltaRecorder()
        return ChatTranscriptDelta(
            inserted: items, reset: true, title: title, truncatedBeforeOffset: truncatedBeforeOffset
        )
    }

    private mutating func consume(_ line: ChatTranscriptLine, decoder: JSONDecoder) {
        switch ClaudeChatLineKind(type: ClaudeChatLineType.of(line.bytes)) {
        case .skipped:
            stats.skipped += 1
        case .malformed:
            stats.malformed += 1
        case let .unknown(type):
            stats.unknown += 1
            insert(.unsupported(type: type), id: "unsupported:@\(line.offset)", lineKey: "@\(line.offset)")
        case .decoded:
            // `try?`: a line that does not decode is skipped by design and counted for the log.
            guard let decoded = try? decoder.decode(ClaudeChatLine.self, from: line.bytes) else {
                stats.malformed += 1
                return
            }
            stats.decoded += 1
            consume(ChatLineContext(line: decoded, offset: line.offset, length: line.bytes.count))
        }
    }

    private mutating func consume(_ context: ChatLineContext) {
        let line = context.line
        guard !line.isSidechain, trackChain(context) else {
            stats.hidden += 1
            return
        }
        // Injected context: in the chain (above), never shown.
        guard !line.isMeta else {
            stats.hidden += 1
            return
        }
        switch line.type {
        case "assistant":
            consumeAssistant(context)
        case "user":
            consumeUser(context)
        case "system":
            consumeSystem(context)
        default:
            consumeTitle(line)
        }
    }

    // MARK: - Item changes

    mutating func insert(_ kind: ChatItemKind, id: ChatItem.ID, lineKey: String) {
        guard positions[id] == nil else {
            return
        }
        items.append(ChatItem(id: id, kind: kind))
        positions[id] = items.count - 1
        itemsByLine[lineKey, default: []].append(id)
        recorder.insert(id)
    }

    /// Changes the item `id`'s kind; nothing when there is no such item.
    mutating func update(_ id: ChatItem.ID, _ change: (inout ChatItemKind) -> Void) {
        guard let position = positions[id] else {
            return
        }
        change(&items[position].kind)
        recorder.update(id)
    }

    mutating func remove(_ ids: Set<ChatItem.ID>) {
        guard !ids.isEmpty else {
            return
        }
        items.removeAll { ids.contains($0.id) }
        positions = Dictionary(uniqueKeysWithValues: items.enumerated().map { ($1.id, $0) })
        for id in ids {
            recorder.remove(id)
        }
    }

    func item(_ id: ChatItem.ID) -> ChatItem? {
        positions[id].map { items[$0] }
    }

    mutating func countOrphanResult() {
        stats.orphanResults += 1
    }
}
