import EditorKit
import SwiftUI
import TerminalUI

/// The lines of a Find in Files preview excerpt: line numbers in the editor's gutter colours, code in its syntax
/// colours and font, the match line on the editor's current-line band with an accent bar at its left edge and its
/// matches on the editor's selection colour. Shows as many whole lines as the pane's height fits, the match line
/// centred (pinned at the file's start or end; `FindPreviewWindow`), never a line cut at the top or bottom; long
/// lines are cut at the right edge. Read-only: plain `Text`, nothing to edit, select or scroll.
struct FindPreviewCode: View {
    let excerpt: FindPreviewExcerpt
    let syntax: SyntaxPalette
    let style: FindPreviewTextStyle
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        GeometryReader { proxy in
            let height = proxy.size.height
            let lineHeight = style.lineHeight
            let count = FindPreviewWindow.lineCount(
                height: height, lineHeight: lineHeight, inset: Layout.findPopupPreviewVerticalPadding
            )
            let shown = visibleLines(count: count)
            let gutterWidth = style.gutterWidth(forLargest: shown.last?.number ?? excerpt.matchLine)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(shown) { line in
                    row(line, gutterWidth: gutterWidth)
                        .frame(height: lineHeight)
                }
            }
            .padding(.top, FindPreviewWindow.topPadding(
                height: height, lineHeight: lineHeight, inset: Layout.findPopupPreviewVerticalPadding
            ))
            .frame(width: proxy.size.width, height: height, alignment: .top)
        }
        .clipped()
        .font(Font(style.font))
        .background(Color(terminalColor: syntax.background))
        .accessibilityElement(children: .combine)
    }

    /// The excerpt's lines the pane has room for (`FindPreviewWindow`): whole lines, the match centred.
    private func visibleLines(count: Int) -> [FindPreviewLine] {
        guard let first = excerpt.lines.first?.number, let last = excerpt.lines.last?.number,
              let range = FindPreviewWindow.visibleLines(
                  matchLine: excerpt.matchLine, available: first ... last, count: count
              )
        else {
            return excerpt.lines
        }
        return excerpt.lines.filter { range.contains($0.number) }
    }

    private func row(_ line: FindPreviewLine, gutterWidth: CGFloat) -> some View {
        let isMatch = line.number == excerpt.matchLine
        return HStack(spacing: Layout.findPopupPreviewGutterSpacing) {
            Text(verbatim: String(line.number)) // A line number, not a count: no grouping separators.
                .foregroundStyle(Color(terminalColor: isMatch ? syntax.lineNumberCurrent : syntax.lineNumber))
                .frame(width: gutterWidth, alignment: .trailing)
            Text(attributed(line, isMatch: isMatch))
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 0)
        }
        .padding(.leading, scale.length(Layout.spacingXLarge))
        .padding(.trailing, scale.length(Layout.spacingMedium))
        .background {
            if isMatch {
                Color(terminalColor: syntax.currentLine)
                    .overlay(alignment: .leading) {
                        palette.accent.frame(width: Layout.findPopupMatchBarWidth)
                    }
            }
        }
    }

    private func attributed(_ line: FindPreviewLine, isMatch: Bool) -> AttributedString {
        let segments = FindPreviewStyling.segments(
            of: line.text, tokens: line.tokens, matches: isMatch ? excerpt.matchRanges : [], tabWidth: style.tabWidth
        )
        var result = AttributedString()
        for segment in segments {
            var piece = AttributedString(segment.text)
            piece.foregroundColor = Color(terminalColor: segment.role.map(syntax.color(for:)) ?? syntax.foreground)
            if segment.isMatch {
                piece.backgroundColor = Color(terminalColor: syntax.selection)
            }
            result += piece
        }
        return result
    }
}
