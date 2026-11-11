/// Block quotes and lists: their lines are collected (with lazy paragraph continuation lines), stripped of the quote
/// marker or the item's indentation, and read again one nesting level deeper. At `MarkdownLimits.maxNesting` neither
/// is recognized, so their lines stay paragraph text.
extension MarkdownBlockReader {
    /// A quote or a list at `index`; the next line's index, or `nil`.
    mutating func containerBlock(
        _ lines: [String],
        at index: Int,
        depth: Int,
        into blocks: inout [MarkdownBlock]
    ) -> Int? {
        guard depth < MarkdownLimits.maxNesting else {
            return nil
        }
        if MarkdownLine.quoteContent(lines[index]) != nil {
            let (inner, next) = Self.quoteLines(lines, at: index, depth: depth)
            blocks.append(.quote(self.blocks(in: inner, depth: depth + 1)))
            return next
        }
        if let marker = MarkdownListMarker(line: lines[index]) {
            let (list, next) = list(lines, at: index, first: marker, depth: depth)
            blocks.append(.list(list))
            return next
        }
        return nil
    }

    /// The quote's content lines: `>` lines, and lazy lines continuing a paragraph inside it.
    private static func quoteLines(_ lines: [String], at index: Int, depth: Int) -> ([String], Int) {
        var inner: [String] = []
        var next = index
        var continuesText = false
        while next < lines.count {
            let line = lines[next]
            if let content = MarkdownLine.quoteContent(line) {
                inner.append(content)
                continuesText = !MarkdownLine.isBlank(content) && MarkdownFence(opening: content) == nil
            } else if continuesText, !MarkdownLine.isBlank(line), !startsBlock(line, depth: depth) {
                inner.append(line)
            } else {
                break
            }
            next += 1
        }
        return (inner, next)
    }

    /// The list starting with `first` at `index`: items of the same kind and symbol, each with its indented
    /// continuation lines.
    private mutating func list(
        _ lines: [String],
        at index: Int,
        first: MarkdownListMarker,
        depth: Int
    ) -> (MarkdownList, Int) {
        var items: [MarkdownListItem] = []
        var marker = first
        var itemLines = [first.content]
        var next = index + 1
        var afterBlank = false
        while next < lines.count {
            let line = lines[next]
            if MarkdownLine.isBlank(line) {
                itemLines.append("")
                afterBlank = true
            } else if MarkdownLine.indentation(line) >= marker.contentIndent {
                itemLines.append(MarkdownLine.droppingIndent(line, columns: marker.contentIndent))
                afterBlank = false
            } else if let sibling = MarkdownListMarker(line: line), marker.continuesList(sibling),
                      !MarkdownLine.isRule(line)
            {
                items.append(item(itemLines, depth: depth))
                (marker, itemLines, afterBlank) = (sibling, [sibling.content], false)
            } else if !afterBlank, !Self.startsBlock(line, depth: depth) {
                itemLines.append(String(line.trimmingWhitespace())) // A lazy paragraph continuation.
            } else {
                break
            }
            next += 1
        }
        items.append(item(itemLines, depth: depth))
        return (MarkdownList(isOrdered: first.isOrdered, start: first.number, items: items), next)
    }

    /// One item's blocks; a leading `[ ]` / `[x]` makes it a task.
    private mutating func item(_ lines: [String], depth: Int) -> MarkdownListItem {
        var content = lines
        var isChecked: Bool?
        if let firstLine = content.first, let (checked, rest) = Self.task(firstLine) {
            isChecked = checked
            content[0] = rest
        }
        return MarkdownListItem(isChecked: isChecked, blocks: blocks(in: content, depth: depth + 1))
    }

    /// `[ ]`, `[x]` or `[X]` then a space or the end: whether it is checked, and the rest of the line.
    private static func task(_ line: String) -> (Bool, String)? {
        let box = line.prefix(3)
        guard box == "[ ]" || box == "[x]" || box == "[X]" else {
            return nil
        }
        let rest = line.dropFirst(3)
        guard rest.isEmpty || rest.first == " " else {
            return nil
        }
        return (box != "[ ]", String(rest.drop { $0 == " " }))
    }
}
