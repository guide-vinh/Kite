import AppKit

/// The short hint near the bottom of a terminal view (step 50 A8), e.g. after ⌘V of an image outside Claude Code and
/// Codex: one line of secondary-size text on a small card in the system's semantic colours (window background, label,
/// separator), so it works in light and dark mode. It never takes a click (hit-testing passes through) or focus (a
/// plain label); `TerminalTransferController` shows it, announces it to VoiceOver and hides it after
/// `TerminalKitTiming.pasteHintDuration`.
final class TerminalPasteHintView: NSView {
    let label = NSTextField(labelWithString: "")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        isHidden = true
        label.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        label.textColor = .labelColor
        label.alignment = .center
        label.lineBreakMode = .byWordWrapping
        label.maximumNumberOfLines = 0
        label.cell?.wraps = true
        addSubview(label)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    override func draw(_: NSRect) {
        let inset = TerminalTransferLayout.hintBorderWidth / 2
        let radius = TerminalTransferLayout.hintCornerRadius
        NSColor.windowBackgroundColor.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill()
        let edge = NSBezierPath(
            roundedRect: bounds.insetBy(dx: inset, dy: inset), xRadius: radius - inset, yRadius: radius - inset
        )
        NSColor.separatorColor.setStroke()
        edge.lineWidth = TerminalTransferLayout.hintBorderWidth
        edge.stroke()
    }

    /// Places the card at the bottom centre of `bounds` of a host that is `flipped` or not, at most
    /// `hintMaximumWidth` wide and never wider than the host less its margins.
    func place(in bounds: CGRect, flipped: Bool) {
        let margin = TerminalTransferLayout.hintMargin
        let horizontal = TerminalTransferLayout.hintHorizontalPadding
        let vertical = TerminalTransferLayout.hintVerticalPadding
        let maximum = min(TerminalTransferLayout.hintMaximumWidth, bounds.width - 2 * margin) - 2 * horizontal
        let measured = label.cell?.cellSize(forBounds: NSRect(
            x: 0, y: 0, width: max(maximum, 0), height: .greatestFiniteMagnitude
        )) ?? .zero
        let textSize = CGSize(width: ceil(min(measured.width, max(maximum, 0))), height: ceil(measured.height))
        let size = CGSize(width: textSize.width + 2 * horizontal, height: textSize.height + 2 * vertical)
        let originY = flipped ? bounds.maxY - margin - size.height : bounds.minY + margin
        frame = CGRect(x: bounds.midX - size.width / 2, y: originY, width: size.width, height: size.height).integral
        label.frame = CGRect(x: horizontal, y: vertical, width: textSize.width, height: textSize.height)
    }
}
