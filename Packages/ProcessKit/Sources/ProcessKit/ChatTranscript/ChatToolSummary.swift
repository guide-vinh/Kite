/// A tool call's one-line summary from its input (design §5): the first of `file_path`, `command`, `pattern`, `url`,
/// `description`, else the first string value by key name; its first non-empty line, capped. Pure.
enum ChatToolSummary {
    static let preferredKeys = ["file_path", "command", "pattern", "url", "description"]

    static func text(for input: ClaudeChatToolInput) -> String {
        let preferred = preferredKeys.lazy.compactMap { input.strings[$0] }.first { !$0.isEmpty }
        let fallback = input.strings.sorted { $0.key < $1.key }.first { !$0.value.isEmpty }?.value
        return oneLine(preferred ?? fallback ?? "")
    }

    static func oneLine(_ text: String) -> String {
        let line = text.split(whereSeparator: \.isNewline).lazy
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty } ?? ""
        return ChatTextPreview.capped(line, maxCharacters: ChatTranscriptLimits.toolSummaryMaxCharacters)
    }
}
