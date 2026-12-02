import CoreKit
import EditorKit
import Foundation

/// What the user does with rows (CHATVIEW, design §5): expand a tool call (its whole input is read on demand),
/// "Show All" of a result (read on demand, capped), follow the bottom or jump to it, copy a code block. The row views
/// call these; each change that can move a row's height is recorded for the list.
extension ChatViewModel {
    func isExpanded(_ id: ChatItem.ID) -> Bool {
        expanded.contains(id)
    }

    /// Opens or closes a row's details; an opened tool call reads its whole input once. Returns that read (tests).
    @discardableResult
    func toggleExpanded(_ id: ChatItem.ID) -> Task<Void, Never>? {
        guard let item = item(id) else {
            return nil
        }
        if expanded.remove(id) == nil {
            expanded.insert(id)
        }
        bump(id)
        guard expanded.contains(id), case let .toolCall(call) = item.kind, details[id]?.input == nil,
              let ref = call.inputRef
        else {
            return nil
        }
        return read(id, into: \.input) { reader throws(ChatTranscriptError) in
            try await reader.toolInputText(ref)
        }
    }

    /// "Show All": the result's whole text, read again from the file and capped by `Limits.chatFullResultCharacters`.
    @discardableResult
    func showFullResult(_ id: ChatItem.ID) -> Task<Void, Never>? {
        guard case let .toolCall(call) = item(id)?.kind, let ref = call.resultRef, details[id]?.fullResult == nil else {
            return nil
        }
        return read(id, into: \.fullResult) { reader throws(ChatTranscriptError) in
            try await reader.toolResultText(ref)
        }
    }

    /// The list scrolled: whether its last row's end is in view. Reaching the bottom hides the pill.
    func noteAtBottom(_ atBottom: Bool) {
        guard atBottom != isAtBottom else {
            return
        }
        isAtBottom = atBottom
        if atBottom {
            hasNewMessages = false
        }
    }

    /// The pill: scroll to the newest row and follow again.
    func jumpToBottom() {
        scrollToBottomRequest += 1
        hasNewMessages = false
    }

    func copy(_ text: String) {
        services.pasteboard.write(text)
    }

    func item(_ id: ChatItem.ID) -> ChatItem? {
        indexByID[id].flatMap { items.indices.contains($0) ? items[$0] : nil }
    }

    /// The parsed Markdown of an assistant text (linked when its links are known), parsed once per text and kept.
    func markdown(for item: ChatItem) -> ChatMarkdownSource? {
        guard case let .assistantText(source) = item.kind else {
            return nil
        }
        let text = linkedTexts[item.id]?.markdown ?? source
        if let cached = markdownCache[item.id], cached.text == text {
            return cached
        }
        let parsed = ChatMarkdownSource(text: text)
        markdownCache[item.id] = parsed
        return parsed
    }

    private func read(
        _ id: ChatItem.ID,
        into part: WritableKeyPath<ChatToolDetail, ChatToolDetail.Content?>,
        _ load: @escaping @Sendable (any ChatTranscriptReading) async throws(ChatTranscriptError) -> String
    ) -> Task<Void, Never>? {
        guard let reader else {
            return nil
        }
        details[id, default: ChatToolDetail()][keyPath: part] = .loading
        bump(id)
        return Task { [weak self] in
            let content: ChatToolDetail.Content
            do {
                let text = try await load(reader)
                let capped = ChatTextCap.characters(text, max: Limits.chatFullResultCharacters)
                content = .loaded(text: capped.text, isCut: capped.isCut)
            } catch {
                content = .unavailable
            }
            guard let self, details[id] != nil, indexByID[id] != nil else {
                return
            }
            details[id]?[keyPath: part] = content
            bump(id)
        }
    }
}
