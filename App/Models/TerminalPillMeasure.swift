import AppKit
import SwiftUI

/// A terminal pill's natural width (step 50 W5, FR-TERM-80): what `TerminalTabButton` takes to show its whole title
/// with its marks and close button: the insets, the state mark and a gap, the title, the secure input lock and a gap
/// (FR-TERM-88), the bell ("needs you") mark and a gap, a gap and the close button (always counted: it shows on hover
/// and on the selected pill), plus
/// `Layout.terminalPillWidthSlack`. Measured in the strip's own pass (no layout round trip), so the first layout is
/// already the settled one. The title is measured at the selected pill's weight, so selecting a pill does not change
/// its width. Glyph widths are the SF Symbols' at the pill's sizes.
struct TerminalPillMeasure {
    let scale: UIScale
    /// The pills' title point size (`SidebarTypography.pillTitlePointSize`).
    let titlePointSize: CGFloat
    /// The glyphs' widths, looked up once per measure.
    private let agentWidths: [TerminalAgentKind: CGFloat]
    private let exitedWidth: CGFloat
    private let bellWidth: CGFloat
    private let lockWidth: CGFloat
    private let closeWidth: CGFloat
    /// The titles' font: the selected pill's weight (the wider one).
    private let titleFont: NSFont

    init(scale: UIScale, titlePointSize: CGFloat) {
        self.scale = scale
        self.titlePointSize = titlePointSize
        let weight = NSFont.Weight.medium
        titleFont = NSFont.systemFont(ofSize: titlePointSize, weight: weight)
        agentWidths = Dictionary(uniqueKeysWithValues: TerminalAgentKind.allCases.map { agent in
            (agent, Self.agentMarkWidth(agent, scale: scale))
        })
        exitedWidth = Self.glyphWidth(SymbolName.exited, pointSize: titlePointSize, weight: weight)
        bellWidth = Self.glyphWidth(SymbolName.terminalBell, token: Typography.terminalPillClaude, scale: scale)
        lockWidth = Self.glyphWidth(SymbolName.terminalSecureInput, token: Typography.terminalPillClaude, scale: scale)
        closeWidth = Self.glyphWidth(SymbolName.dismiss, token: Typography.editorTabClose, scale: scale)
    }

    /// The natural width of the pill of `tab`, with the state mark `mark` and, with `showsSecureInput`, the lock.
    @MainActor
    func naturalWidth(of tab: TerminalTab, mark: TerminalPillMark, showsSecureInput: Bool = false) -> CGFloat {
        naturalWidth(
            title: tab.pillTitle(mark: mark),
            mark: mark,
            showsAttentionMark: TerminalPillAgentMarks.showsAttentionMark(
                bellMarked: tab.bell.isMarked, state: tab.agentState
            ),
            showsSecureInput: showsSecureInput
        )
    }

    func naturalWidth(
        title: String, mark: TerminalPillMark, showsAttentionMark: Bool, showsSecureInput: Bool = false
    ) -> CGFloat {
        let gap = scale.length(Layout.terminalPillInnerGap)
        let parts: [CGFloat] = [
            2 * scale.length(Layout.terminalPillHorizontalPadding),
            (markWidth(mark).map { $0 + gap }) ?? 0,
            textWidth(title),
            showsSecureInput ? gap + lockWidth : 0,
            showsAttentionMark ? gap + bellWidth : 0,
            gap + closeWidth,
            Layout.terminalPillWidthSlack,
        ]
        return ceil(parts.reduce(0, +))
    }

    /// The state mark's width; `nil` when the pill shows none.
    private func markWidth(_ mark: TerminalPillMark) -> CGFloat? {
        switch mark {
        case .none: nil
        case .running: scale.length(Layout.terminalPillDotSize)
        case let .agent(agent): agentWidths[agent]
        case .exited: exitedWidth
        }
    }

    private func textWidth(_ text: String) -> CGFloat {
        ceil((text as NSString).size(withAttributes: [.font: titleFont]).width)
    }

    /// The width of `agent`'s mark at `scale`. The pill draws the mark in a frame this wide, so the measure and the
    /// drawing agree: SwiftUI lays the code glyph out up to 1 pt wider than its symbol image (POL2).
    static func agentMarkWidth(_ agent: TerminalAgentKind, scale: UIScale) -> CGFloat {
        glyphWidth(agent.markSymbol, token: Typography.terminalPillClaude, scale: scale)
    }

    private static func glyphWidth(_ symbol: String, token: FontToken, scale: UIScale) -> CGFloat {
        glyphWidth(symbol, pointSize: scale.resolvedSize(token), weight: appKitWeight(token.weight))
    }

    /// An SF Symbol's width at `pointSize` and `weight`; the point size when the symbol is missing (it then draws
    /// nothing, and the pill keeps a little room).
    private static func glyphWidth(_ symbol: String, pointSize: CGFloat, weight: NSFont.Weight) -> CGFloat {
        let configuration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration)
        return ceil(image?.size.width ?? pointSize)
    }

    /// The AppKit weight of the pill's glyph tokens (regular when none is set).
    private static func appKitWeight(_ weight: Font.Weight?) -> NSFont.Weight {
        switch weight {
        case .some(.medium): .medium
        case .some(.semibold): .semibold
        case .some(.bold): .bold
        default: .regular
        }
    }
}
