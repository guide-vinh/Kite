import AppKit

/// Colors a buffer's text with layout-manager temporary attributes, incrementally and lazily.
///
/// - The `LineStateCache` covers only a lexed **prefix** of the document (`cache.lineCount` ≤ buffer lines): lines
///   are lexed when they come within `EditorLimits.highlightMarginLines` of the visible range, never the whole
///   document up front, and there is no background pass [design choice: jumping to the end of a long file lexes
///   the skipped lines at that moment; tokenizing is ~6 ms per 10k lines in Release].
/// - On an edit the cache drops the lexed lines past the visible range + margin, so even an edit that opens a block
///   comment re-lexes at most the visible lines; the dropped lines are re-lexed when they become visible.
/// - Lines whose tokens changed are queued in `pendingLines` and colored on the next `highlight(visibleLines:)`
///   (called before drawing), when the layout manager has caught up with the edit.
/// - Temporary attributes are not part of the text storage: no undo entries, no change count, no dirty state.
@MainActor
final class SyntaxHighlighter {
    private let buffer: EditorBuffer
    private weak var layoutManager: NSLayoutManager?
    private var tokenizer: any SyntaxTokenizer
    private var cache: LineStateCache
    private var colors: [SyntaxTokenRole: NSColor] = [:]
    private var pendingLines = IndexSet()
    private var visibleEndLine = 0
    private(set) var language: SyntaxLanguage
    private(set) var palette: SyntaxPalette
    private(set) var isEnabled: Bool
    /// Lines re-tokenized by the last edit (diagnostics and tests).
    private(set) var lastEditRelexedLineCount = 0

    init(
        buffer: EditorBuffer,
        layoutManager: NSLayoutManager,
        language: SyntaxLanguage,
        palette: SyntaxPalette,
        isEnabled: Bool
    ) {
        self.buffer = buffer
        self.layoutManager = layoutManager
        self.language = language
        self.palette = palette
        self.isEnabled = isEnabled
        tokenizer = language.tokenizer
        cache = LineStateCache(tokenizer: tokenizer, lineCount: 0)
        colors = Self.colors(for: palette)
    }

    /// Lines lexed so far (a prefix of the document).
    var lexedLineCount: Int {
        cache.lineCount
    }

    /// Applies a new language, palette or on/off state; any change recolors lazily from scratch.
    func configure(language: SyntaxLanguage, palette: SyntaxPalette, isEnabled: Bool) {
        guard language != self.language || palette != self.palette || isEnabled != self.isEnabled else {
            return
        }
        self.language = language
        self.palette = palette
        self.isEnabled = isEnabled
        tokenizer = language.tokenizer
        colors = Self.colors(for: palette)
        reset()
    }

    /// Forgets all lexing and removes every color (the next `highlight(visibleLines:)` starts over).
    func reset() {
        cache = LineStateCache(tokenizer: tokenizer, lineCount: 0)
        pendingLines = IndexSet()
        layoutManager?.removeTemporaryAttribute(
            .foregroundColor,
            forCharacterRange: NSRange(location: 0, length: buffer.storage.length)
        )
    }

    /// Updates the lexed prefix for an edit (text and line index already updated) and queues changed lines.
    func bufferDidEdit(_ edit: LineIndexEdit) {
        lastEditRelexedLineCount = 0
        let lower = edit.oldLines.lowerBound
        guard isEnabled, lower < cache.lineCount else {
            return
        }
        pendingLines.remove(integersIn: edit.oldLines)
        pendingLines.shift(startingAt: edit.oldLines.upperBound, by: edit.lineDelta)
        guard edit.oldLines.upperBound <= cache.lineCount else {
            truncate(at: lower)
            return
        }
        cache.replaceLines(in: edit.oldLines, with: edit.newLineCount)
        visibleEndLine = max(0, visibleEndLine + edit.lineDelta)
        truncate(at: max(visibleEndLine + EditorLimits.highlightMarginLines, lower + edit.newLineCount + 1))
        lastEditRelexedLineCount = relex(from: lower).count
    }

    /// Lexes up to the visible range + margin and colors the queued lines near it. Call before drawing.
    func highlight(visibleLines: Range<Int>) {
        guard isEnabled, let layoutManager else {
            return
        }
        visibleEndLine = visibleLines.upperBound
        let target = min(visibleLines.upperBound + EditorLimits.highlightMarginLines, buffer.lineCount)
        if cache.lineCount < target {
            let from = cache.lineCount
            cache.replaceLines(in: from ..< from, with: target - from)
            relex(from: from)
        }
        let margin = EditorLimits.highlightMarginLines
        let window = max(0, visibleLines.lowerBound - margin) ..< min(cache.lineCount, target)
        guard !window.isEmpty else {
            return
        }
        let lines = Array(pendingLines[pendingLines.indexRange(in: window)])
        pendingLines.remove(integersIn: window)
        for line in lines {
            color(line: line, in: layoutManager)
        }
    }

    /// The tokens of `line` (lexing the prefix down to it first when needed); empty while highlighting is off.
    /// For bracket matching and auto-close (strings and comments are skipped there).
    func tokens(ofLine line: Int) -> [SyntaxToken] {
        guard isEnabled, line >= 0, line < buffer.lineCount else {
            return []
        }
        let text = buffer.storage.mutableString.substring(with: buffer.lineIndex.contentRange(ofLine: line))
        return tokenizer.tokenize(line: text, startState: startState(ofLine: line)).tokens
    }

    /// The role text typed at `location` would get: the caret's line is tokenized with a probe letter inserted
    /// there, so a caret inside a string or comment (also one still open at the line's end) is told apart from one
    /// right after a closed string. `nil` for plain text or while highlighting is off.
    func role(insertingAt location: Int) -> SyntaxTokenRole? {
        guard isEnabled, location >= 0, location <= buffer.storage.length else {
            return nil
        }
        let line = buffer.lineIndex.line(containing: location)
        let range = buffer.lineIndex.contentRange(ofLine: line)
        let text = buffer.storage.mutableString.substring(with: range) as NSString
        let column = min(max(0, location - range.location), text.length)
        let probed = text.replacingCharacters(in: NSRange(location: column, length: 0), with: Self.probe)
        let tokens = tokenizer.tokenize(line: probed, startState: startState(ofLine: line)).tokens
        return tokens.first { $0.range.contains(column) }?.role
    }

    /// The state `line` starts in, lexing the document down to it first when it is past the lexed prefix.
    private func startState(ofLine line: Int) -> LineState {
        if cache.lineCount < line {
            let from = cache.lineCount
            cache.replaceLines(in: from ..< from, with: line - from)
            relex(from: from)
        }
        return cache.startState(ofLine: line)
    }

    /// The letter `role(insertingAt:)` inserts: an identifier letter, which never ends a string or comment.
    private static let probe = "a"

    @discardableResult
    private func relex(from line: Int) -> Range<Int> {
        let buffer = buffer
        return cache.relex(
            from: line,
            lines: { buffer.storage.mutableString.substring(with: buffer.lineIndex.contentRange(ofLine: $0)) },
            visit: { index, _ in pendingLines.insert(index) }
        )
    }

    /// Drops lexed lines from `line` on (they are re-lexed when they become visible).
    private func truncate(at line: Int) {
        guard line < cache.lineCount else {
            return
        }
        let end = cache.lineCount
        cache.replaceLines(in: line ..< end, with: 0)
        pendingLines.remove(integersIn: line ..< end)
    }

    private func color(line: Int, in layoutManager: NSLayoutManager) {
        let range = buffer.lineIndex.contentRange(ofLine: line)
        let text = buffer.storage.mutableString.substring(with: range)
        let tokens = tokenizer.tokenize(line: text, startState: cache.startState(ofLine: line)).tokens
        layoutManager.removeTemporaryAttribute(.foregroundColor, forCharacterRange: range)
        for token in tokens {
            let lower = min(token.range.lowerBound, range.length)
            let upper = min(token.range.upperBound, range.length)
            guard upper > lower, let color = colors[token.role] else {
                continue
            }
            layoutManager.addTemporaryAttribute(
                .foregroundColor,
                value: color,
                forCharacterRange: NSRange(location: range.location + lower, length: upper - lower)
            )
        }
    }

    private static func colors(for palette: SyntaxPalette) -> [SyntaxTokenRole: NSColor] {
        Dictionary(uniqueKeysWithValues: SyntaxTokenRole.allCases.map { ($0, NSColor(palette.color(for: $0))) })
    }
}
