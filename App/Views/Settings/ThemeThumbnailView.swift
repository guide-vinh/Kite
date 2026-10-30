import CoreKit
import SwiftUI

/// A miniature project window drawn from one theme's tokens, in the current light/dark appearance: a title bar strip
/// with the accent dot, the tinted sidebar with tree rows and a selection bar, the content area, and a terminal strip
/// with coloured ANSI "text" bars. Decoration only (the card around it carries the accessibility label).
struct ThemeThumbnailView: View {
    let theme: ThemeID
    @Environment(\.colorScheme) private var colorScheme

    private var palette: Palette {
        Palette(theme: theme)
    }

    private static let width = Layout.themeThumbnailWidth
    private static let height = Layout.themeThumbnailHeight
    private static let sidebarWidth = width * Layout.thumbnailSidebarFraction
    private static let contentWidth = width - sidebarWidth
    private static let bodyHeight = height - Layout.thumbnailTitleBarHeight
    private static let terminalHeight = bodyHeight * Layout.thumbnailTerminalFraction

    var body: some View {
        VStack(spacing: 0) {
            titleBar
            HStack(spacing: 0) {
                sidebar
                VStack(spacing: 0) {
                    content
                    terminalStrip
                }
            }
        }
        .frame(width: Self.width, height: Self.height)
        .clipShape(RoundedRectangle(cornerRadius: Layout.themeThumbnailCornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Layout.themeThumbnailCornerRadius)
                .strokeBorder(palette.separator, lineWidth: Layout.hairlineWidth)
        }
        .accessibilityHidden(true)
    }

    /// Three window-control dots and, at the trailing end, the theme's accent dot.
    private var titleBar: some View {
        HStack(spacing: Layout.thumbnailDotSpacing) {
            ForEach(0 ..< Layout.thumbnailWindowControlCount, id: \.self) { _ in
                Circle().fill(palette.separator).frame(width: Layout.thumbnailDotSize)
            }
            Spacer(minLength: 0)
            Circle().fill(palette.accent).frame(width: Layout.thumbnailDotSize)
        }
        .padding(.horizontal, Layout.thumbnailInset)
        .frame(width: Self.width, height: Layout.thumbnailTitleBarHeight)
        .background(palette.tabStripBackground)
    }

    /// The sidebar: material stand-in plus the theme's tint, tree rows, one of them selected.
    private var sidebar: some View {
        let inner = Self.sidebarWidth - 2 * Layout.thumbnailInset
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(Layout.thumbnailTreeRowWidths.enumerated()), id: \.offset) { index, share in
                let isSelected = index == Layout.thumbnailSelectedRow
                bar(width: inner * share, color: isSelected ? palette.onSelection : palette.secondaryLabel)
                    .frame(width: inner, height: Layout.thumbnailRowHeight, alignment: .leading)
                    .padding(.horizontal, Layout.thumbnailInset / 2)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: Layout.thumbnailBarCornerRadius)
                                .fill(palette.selectionFill)
                        }
                    }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, Layout.thumbnailInset)
        .padding(.horizontal, Layout.thumbnailInset / 2)
        .frame(width: Self.sidebarWidth, height: Self.bodyHeight)
        .background {
            Color(nsColor: .windowBackgroundColor)
                .overlay(palette.sidebarTint.opacity(Palette.sidebarTintOpacity))
        }
    }

    /// The content area: a title line in the label colour and detail lines in the secondary colour.
    private var content: some View {
        let inner = Self.contentWidth - 2 * Layout.thumbnailInset
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(Layout.thumbnailContentLineWidths.enumerated()), id: \.offset) { index, share in
                bar(width: inner * share, color: index == 0 ? palette.label : palette.secondaryLabel)
                    .frame(height: Layout.thumbnailRowHeight)
            }
            Spacer(minLength: 0)
        }
        .padding(Layout.thumbnailInset)
        .frame(width: Self.contentWidth, height: Self.bodyHeight - Self.terminalHeight, alignment: .leading)
        .background(palette.contentBackground)
    }

    /// The terminal strip in the theme's own terminal palette: green, blue and yellow output bars.
    private var terminalStrip: some View {
        let terminal = KiteTheme.terminalTheme(for: theme, colorScheme: colorScheme)
        let inks = [terminal.ansi.green, terminal.ansi.blue, terminal.ansi.yellow]
        let inner = Self.contentWidth - 2 * Layout.thumbnailInset
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(zip(Layout.thumbnailTerminalBarWidths, inks).enumerated()), id: \.offset) { _, item in
                bar(width: inner * item.0, color: Color(terminalColor: item.1))
                    .frame(height: Layout.thumbnailRowHeight)
            }
            Spacer(minLength: 0)
        }
        .padding(Layout.thumbnailInset)
        .frame(width: Self.contentWidth, height: Self.terminalHeight, alignment: .leading)
        .background(Color(terminalColor: terminal.background))
    }

    private func bar(width: CGFloat, color: Color) -> some View {
        RoundedRectangle(cornerRadius: Layout.thumbnailBarCornerRadius)
            .fill(color)
            .frame(width: width, height: Layout.thumbnailBarHeight)
    }
}
