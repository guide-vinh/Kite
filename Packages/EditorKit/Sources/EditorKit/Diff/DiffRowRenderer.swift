import AppKit
import CoreText

/// Turns rows into CoreText lines, only for rows being drawn, and keeps the most recent ones
/// (`DiffLimits.renderedRowCacheSize`). Inside an emphasis span the text is `Label` with no syntax colour (spec §7: the
/// token solve assumes it).
@MainActor
final class DiffRowRenderer {
    private(set) var font: NSFont
    private(set) var hunkFont: NSFont
    private var syntaxColors: [SyntaxTokenRole: NSColor]
    private var foreground: NSColor
    private var hunkText: NSColor
    private var paragraph: NSParagraphStyle
    private var cache: [Int: CTLine] = [:]

    init(configuration: DiffViewConfiguration) {
        font = Self.font(for: configuration)
        hunkFont = Self.hunkFont(for: configuration)
        syntaxColors = Self.colors(for: configuration.syntax)
        foreground = NSColor(configuration.syntax.foreground)
        hunkText = NSColor(configuration.colors.hunkText)
        paragraph = Self.paragraph(font: font, tabWidth: configuration.tabWidth)
    }

    /// The width of one column of the code font.
    var columnWidth: CGFloat {
        ("0" as NSString).size(withAttributes: [.font: font]).width
    }

    func configure(_ configuration: DiffViewConfiguration) {
        font = Self.font(for: configuration)
        hunkFont = Self.hunkFont(for: configuration)
        syntaxColors = Self.colors(for: configuration.syntax)
        foreground = NSColor(configuration.syntax.foreground)
        hunkText = NSColor(configuration.colors.hunkText)
        paragraph = Self.paragraph(font: font, tabWidth: configuration.tabWidth)
        invalidate()
    }

    /// Forgets rendered rows (new rows or colours).
    func invalidate() {
        cache.removeAll(keepingCapacity: true)
    }

    /// The line of `row`, at index `index` of the column.
    func line(for row: DiffRow, at index: Int) -> CTLine {
        if let cached = cache[index] {
            return cached
        }
        if cache.count >= DiffLimits.renderedRowCacheSize {
            cache.removeAll(keepingCapacity: true)
        }
        let line = CTLineCreateWithAttributedString(attributed(row))
        cache[index] = line
        return line
    }

    /// `row` in the black a find match shows its text in. Not kept: only rows with a match on screen ask for it.
    func matchLine(for row: DiffRow) -> CTLine {
        let text = NSMutableAttributedString(attributedString: attributed(row))
        text.addAttribute(.foregroundColor, value: NSColor.black, range: NSRange(location: 0, length: text.length))
        return CTLineCreateWithAttributedString(text)
    }

    private func attributed(_ row: DiffRow) -> NSAttributedString {
        guard row.kind != .hunk else {
            return NSAttributedString(string: row.text, attributes: [.font: hunkFont, .foregroundColor: hunkText])
        }
        let text = NSMutableAttributedString(string: row.text, attributes: [
            .font: font, .foregroundColor: foreground, .paragraphStyle: paragraph, .ligature: 0,
        ])
        let length = text.length
        for token in row.tokens {
            if let color = syntaxColors[token.role], let range = clamped(token.range, to: length) {
                text.addAttribute(.foregroundColor, value: color, range: range)
            }
        }
        for span in row.emphasis {
            if let range = clamped(span, to: length) {
                text.addAttribute(.foregroundColor, value: foreground, range: range)
            }
        }
        return text
    }

    private func clamped(_ range: Range<Int>, to length: Int) -> NSRange? {
        let lower = min(range.lowerBound, length)
        let upper = min(range.upperBound, length)
        return upper > lower ? NSRange(location: lower, length: upper - lower) : nil
    }

    private static func font(for configuration: DiffViewConfiguration) -> NSFont {
        let size = CGFloat(configuration.fontSize)
        if let name = configuration.fontName, let font = NSFont(name: name, size: size) {
            return font
        }
        return .monospacedSystemFont(ofSize: size, weight: .regular)
    }

    private static func hunkFont(for configuration: DiffViewConfiguration) -> NSFont {
        .monospacedSystemFont(ofSize: CGFloat(configuration.metrics.hunkFontSize), weight: .medium)
    }

    private static func colors(for palette: SyntaxPalette) -> [SyntaxTokenRole: NSColor] {
        Dictionary(uniqueKeysWithValues: SyntaxTokenRole.allCases.map { ($0, NSColor(palette.color(for: $0))) })
    }

    private static func paragraph(font: NSFont, tabWidth: Int) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.tabStops = []
        style.defaultTabInterval = ("0" as NSString).size(withAttributes: [.font: font]).width * CGFloat(tabWidth)
        return style
    }
}
