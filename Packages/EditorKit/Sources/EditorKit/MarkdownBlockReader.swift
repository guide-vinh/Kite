/// The state of one parse (`MarkdownBlockParser`): reads lines into blocks, recursing into quotes and list items
/// (`MarkdownBlockReader+Containers`). It carries the heading slugger, so anchors are unique across the document.
struct MarkdownBlockReader {
    private var slugger = MarkdownHeadingSlugger()

    /// The blocks of `lines`, a document or a container's content at nesting `depth`.
    mutating func blocks(in lines: [String], depth: Int) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        var paragraph: [String] = []
        var index = 0
        while index < lines.count {
            index = step(lines, at: index, depth: depth, blocks: &blocks, paragraph: &paragraph)
        }
        Self.flush(&paragraph, into: &blocks)
        return blocks
    }

    /// Reads the block starting at `index` (or adds the line to the open paragraph); returns the next line's index.
    private mutating func step(
        _ lines: [String],
        at index: Int,
        depth: Int,
        blocks: inout [MarkdownBlock],
        paragraph: inout [String]
    ) -> Int {
        let line = lines[index]
        if MarkdownLine.isBlank(line) {
            Self.flush(&paragraph, into: &blocks)
            return index + 1
        }
        if !paragraph.isEmpty {
            if let level = MarkdownLine.setextLevel(line) {
                blocks.append(heading(level: level, text: Self.paragraphText(paragraph)))
                paragraph = []
                return index + 1
            }
            guard Self.startsBlock(line, depth: depth) || Self.table(in: lines, at: index) != nil else {
                paragraph.append(line)
                return index + 1
            }
            Self.flush(&paragraph, into: &blocks)
        }
        if let next = leafBlock(lines, at: index, into: &blocks) {
            return next
        }
        if let next = containerBlock(lines, at: index, depth: depth, into: &blocks) {
            return next
        }
        paragraph.append(line)
        return index + 1
    }

    /// Indented code, a fence, a heading, a rule or a table at `index`; the next line's index, or `nil`.
    private mutating func leafBlock(_ lines: [String], at index: Int, into blocks: inout [MarkdownBlock]) -> Int? {
        let line = lines[index]
        if MarkdownLine.indentation(line) >= MarkdownLine.codeIndent {
            let (text, next) = Self.indentedCode(lines, at: index)
            blocks.append(.code(language: nil, text: text))
            return next
        }
        if let fence = MarkdownFence(opening: line) {
            let (text, next) = Self.fencedCode(lines, at: index, fence: fence)
            blocks.append(.code(language: fence.language, text: text))
            return next
        }
        if let (level, text) = MarkdownLine.atxHeading(line) {
            blocks.append(heading(level: level, text: text))
            return index + 1
        }
        if MarkdownLine.isRule(line) {
            blocks.append(.rule)
            return index + 1
        }
        if let (table, next) = Self.table(in: lines, at: index) {
            blocks.append(.table(table))
            return next
        }
        return nil
    }

    /// Whether `line` interrupts an open paragraph (lazy continuation lines do not).
    static func startsBlock(_ line: String, depth: Int) -> Bool {
        if MarkdownFence(opening: line) != nil || MarkdownLine.atxHeading(line) != nil || MarkdownLine.isRule(line) {
            return true
        }
        guard depth < MarkdownLimits.maxNesting else {
            return false
        }
        if MarkdownLine.quoteContent(line) != nil {
            return true
        }
        return MarkdownListMarker(line: line)?.canInterruptParagraph ?? false
    }

    private mutating func heading(level: Int, text: String) -> MarkdownBlock {
        .heading(level: level, text: text, anchor: slugger.anchor(for: text))
    }

    // MARK: Leaf blocks

    /// Closes the open paragraph: an image-only paragraph becomes `.images`.
    private static func flush(_ paragraph: inout [String], into blocks: inout [MarkdownBlock]) {
        guard !paragraph.isEmpty else {
            return
        }
        let text = paragraphText(paragraph)
        blocks.append(MarkdownImageScanner.images(in: text).map(MarkdownBlock.images) ?? .paragraph(text))
        paragraph = []
    }

    /// The paragraph's lines joined: soft breaks become spaces, hard breaks (two trailing spaces or `\`) `\n`.
    static func paragraphText(_ lines: [String]) -> String {
        var text = ""
        for (offset, line) in lines.enumerated() {
            let isLast = offset == lines.count - 1
            var content = Substring(line).drop { $0 == " " || $0 == "\t" }
            let isHardBreak = !isLast && (content.hasSuffix("  ") || content.hasSuffix("\\"))
            if !isLast, content.hasSuffix("\\") {
                content = content.dropLast()
            }
            text += content.trimmingWhitespace()
            if !isLast {
                text += isHardBreak ? "\n" : " "
            }
        }
        return text
    }

    /// Lines indented four or more (and the blank lines between them), without that indentation.
    private static func indentedCode(_ lines: [String], at index: Int) -> (String, Int) {
        var content: [String] = []
        var next = index
        var end = index
        while next < lines.count,
              MarkdownLine.isBlank(lines[next]) || MarkdownLine.indentation(lines[next]) >= MarkdownLine.codeIndent
        {
            content.append(MarkdownLine.droppingIndent(lines[next], columns: MarkdownLine.codeIndent))
            next += 1
            if !MarkdownLine.isBlank(lines[next - 1]) {
                end = next
            }
        }
        return (content.prefix(end - index).joined(separator: "\n"), end)
    }

    /// The lines after the opening fence up to its closing fence (or the end), the fence's indentation removed.
    private static func fencedCode(_ lines: [String], at index: Int, fence: MarkdownFence) -> (String, Int) {
        var content: [String] = []
        var next = index + 1
        while next < lines.count, !fence.isClosed(by: lines[next]) {
            content.append(MarkdownLine.droppingIndent(lines[next], columns: fence.indent))
            next += 1
        }
        return (content.joined(separator: "\n"), min(next + 1, lines.count))
    }

    /// A pipe table whose header is `lines[index]` and delimiter row the next line; rows run to a blank line or
    /// another block.
    static func table(in lines: [String], at index: Int) -> (MarkdownTable, Int)? {
        guard index + 1 < lines.count, MarkdownLine.indentation(lines[index]) < MarkdownLine.codeIndent,
              let header = MarkdownTableRow.cells(lines[index]),
              let alignments = MarkdownTableRow.alignments(lines[index + 1]),
              header.count == alignments.count, header.count <= MarkdownLimits.maxTableColumns
        else {
            return nil
        }
        var rows: [[String]] = []
        var next = index + 2
        while next < lines.count, !MarkdownLine.isBlank(lines[next]), !startsBlock(lines[next], depth: 0) {
            let cells = MarkdownTableRow.cells(lines[next]) ?? [String(lines[next].trimmingWhitespace())]
            rows.append(MarkdownTableRow.fitted(cells, to: header.count))
            next += 1
        }
        return (MarkdownTable(header: header, alignments: alignments, rows: rows), next)
    }
}
