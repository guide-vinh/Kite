import CoreKit

extension ChatTranscriptBuilder {
    /// An assistant line: its blocks, in order. Text blocks that follow each other in one message (`message.id`) are
    /// one item; thinking, tool calls and unknown blocks are items of their own.
    mutating func consumeAssistant(_ context: ChatLineContext) {
        let line = context.line
        let blocks = line.message?.content.blockList ?? []
        if line.isApiErrorMessage {
            openText = nil
            let text = line.message?.content.joinedText ?? ""
            insert(.apiError(text: text), id: "error:\(context.key)", lineKey: context.key)
            return
        }
        let messageID = line.message?.id ?? context.key
        for (index, block) in blocks.enumerated() {
            consumeAssistantBlock(block, index: index, messageID: messageID, context: context)
        }
    }

    private mutating func consumeAssistantBlock(
        _ block: ClaudeChatBlock, index: Int, messageID: String, context: ChatLineContext
    ) {
        let key = context.key
        switch block {
        case let .text(text):
            appendText(text, messageID: messageID, id: "text:\(key):\(index)", lineKey: key)
            return
        case let .thinking(count, isRedacted):
            insert(
                .thinking(characterCount: count, isRedacted: isRedacted),
                id: "thinking:\(key):\(index)",
                lineKey: key
            )
        case let .toolUse(id, name, input):
            let call = ChatToolCall(
                id: id, name: name, summary: ChatToolSummary.text(for: input), inputRef: context.reference([index])
            )
            insert(.toolCall(call), id: Self.toolItemID(id), lineKey: key)
        case .toolResult:
            insert(.unsupported(type: "tool_result"), id: "unsupported:\(key):\(index)", lineKey: key)
        case .image:
            insert(.unsupported(type: "image"), id: "unsupported:\(key):\(index)", lineKey: key)
        case let .unsupported(type):
            insert(.unsupported(type: type), id: "unsupported:\(key):\(index)", lineKey: key)
        }
        openText = nil
    }

    private mutating func appendText(_ text: String, messageID: String, id: ChatItem.ID, lineKey: String) {
        if let open = openText, open.messageID == messageID, items.last?.id == open.itemID {
            update(open.itemID) { kind in
                if case let .assistantText(markdown) = kind {
                    kind = .assistantText(markdown: markdown + "\n\n" + text)
                }
            }
            return
        }
        insert(.assistantText(markdown: text), id: id, lineKey: lineKey)
        openText = (messageID, id)
    }

    static func toolItemID(_ toolUseID: String) -> ChatItem.ID {
        "tool:\(toolUseID)"
    }
}
