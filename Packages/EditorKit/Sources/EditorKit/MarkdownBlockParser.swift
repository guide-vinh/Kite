/// Parses Markdown source into blocks for the preview: a pure, synchronous function (callers run it off the main
/// actor). It reads the CommonMark / GitHub block structure the preview shows — ATX and setext headings, paragraphs,
/// fenced and indented code, block quotes, bullet, ordered and task lists with nesting, thematic breaks and pipe
/// tables — and leaves inline syntax inside the text. Raw HTML is never interpreted (it stays paragraph text), link
/// reference definitions are not resolved, and malformed input never fails: whatever is not a block is a paragraph.
/// Container nesting is bounded (`MarkdownLimits.maxNesting`), so the work stays linear in the input.
public enum MarkdownBlockParser {
    public static func parse(_ text: String) -> [MarkdownBlock] {
        let lines = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            .map(MarkdownLine.expandingTabs)
        var reader = MarkdownBlockReader()
        return reader.blocks(in: lines, depth: 0)
    }
}
