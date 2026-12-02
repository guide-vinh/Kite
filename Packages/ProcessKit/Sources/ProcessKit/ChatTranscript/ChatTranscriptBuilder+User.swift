import CoreKit

extension ChatTranscriptBuilder {
    /// A user line: a typed prompt (with pasted images), a slash command, an interruption, a compaction summary, or
    /// tool results that update their tool calls.
    mutating func consumeUser(_ context: ChatLineContext) {
        let line = context.line
        openText = nil
        let content = line.message?.content ?? .blocks([])
        if line.isCompactSummary {
            attachCompactSummary(content.joinedText, lineKey: context.key)
            return
        }
        var texts: [String] = []
        var images: [ChatImageRef] = []
        let blocks = content.blockList
        let resultCount = blocks.count {
            if case .toolResult = $0 {
                true
            } else {
                false
            }
        }
        for (index, block) in blocks.enumerated() {
            switch block {
            case let .text(text):
                texts.append(text)
            case let .image(image):
                images.append(context.imageRef(image, blockPath: [index]))
            case let .toolResult(toolUseID, isError, result):
                let patch = resultCount == 1 ? line.toolUseResult : nil
                attachResult(toolUseID, isError: isError, content: result, toolUseResult: patch, at: [index], context)
            case .thinking, .toolUse, .unsupported:
                break
            }
        }
        addPrompt(texts.joined(separator: "\n"), images: images, lineKey: context.key)
    }

    private mutating func addPrompt(_ text: String, images: [ChatImageRef], lineKey: String) {
        guard !text.isEmpty || !images.isEmpty else {
            return
        }
        if images.isEmpty, let note = ChatCommandText.note(from: text) {
            if note.kind == .interruption {
                interruptRunningTools()
            }
            insert(.systemNote(kind: note.kind, text: note.text), id: "note:\(lineKey)", lineKey: lineKey)
            return
        }
        insert(.userPrompt(text: text, images: images), id: "user:\(lineKey)", lineKey: lineKey)
    }

    private mutating func attachResult(
        _ toolUseID: String, isError: Bool, content: ClaudeChatContent, toolUseResult: ClaudeChatToolUseResult?,
        at blockPath: [Int], _ context: ChatLineContext
    ) {
        let id = Self.toolItemID(toolUseID)
        guard case var .toolCall(call) = item(id)?.kind else {
            countOrphanResult()
            return
        }
        let preview = ChatTextPreview(
            content.joinedText,
            maxLines: ChatTranscriptLimits.toolResultPreviewMaxLines,
            maxCharacters: ChatTranscriptLimits.toolResultPreviewMaxCharacters
        )
        call.resultPreview = preview.text
        call.resultRef = preview.isTruncated ? context.reference(blockPath) : nil
        call.images = Self.images(in: content, at: blockPath, context)
        call.status = Self.status(isError: isError, toolName: call.name, toolUseResult: toolUseResult)
        if Self.patchTools.contains(call.name), let hunks = toolUseResult?.structuredPatch {
            call.editPatch = ChatEditPatchConversion.patch(from: hunks)
        }
        update(id) { $0 = .toolCall(call) }
    }

    /// Tools whose `toolUseResult.structuredPatch` is shown as a diff.
    static let patchTools: Set = ["Edit", "MultiEdit"]
    /// Tools whose `toolUseResult.interrupted` marks the call interrupted.
    static let interruptibleTools: Set = ["Bash"]

    private static func status(
        isError: Bool, toolName: String, toolUseResult: ClaudeChatToolUseResult?
    ) -> ChatToolCallStatus {
        if interruptibleTools.contains(toolName), toolUseResult?.interrupted == true {
            return .interrupted
        }
        return isError ? .error : .ok
    }

    private static func images(
        in content: ClaudeChatContent, at blockPath: [Int], _ context: ChatLineContext
    ) -> [ChatImageRef] {
        guard case let .blocks(blocks) = content else {
            return []
        }
        return blocks.enumerated().compactMap { index, block in
            guard case let .image(image) = block else {
                return nil
            }
            return context.imageRef(image, blockPath: blockPath + [index])
        }
    }

    /// The user interrupted: tool calls still running will never get a result.
    private mutating func interruptRunningTools() {
        let running = items.compactMap { item -> ChatItem.ID? in
            guard case let .toolCall(call) = item.kind, call.status == .running else {
                return nil
            }
            return item.id
        }
        for id in running {
            update(id) { kind in
                if case var .toolCall(call) = kind {
                    call.status = .interrupted
                    kind = .toolCall(call)
                }
            }
        }
    }
}
