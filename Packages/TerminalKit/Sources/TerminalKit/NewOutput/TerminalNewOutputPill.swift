import AppKit

/// The "new output below" pill (brief KX-05) at the bottom centre of the Kite engine's terminal view: "New output"
/// and a down arrow on a capsule in the system's semantic colours (window background, label, separator; hover and
/// press fills from the system fills), so it works in light and dark mode. A click calls `onPress` (the view returns
/// to live, as ⌘End). It acts on the first click, also in a window that is not key; it never becomes first responder,
/// so the terminal keeps the keyboard focus; the click never reaches the terminal (no text selection starts under
/// it). Hidden, it takes no click and drops its hover. Strings from `TerminalNewOutputStrings`, sizes from
/// `TerminalNewOutputLayout`.
@MainActor
final class TerminalNewOutputPill: NSView {
    let label = NSTextField(labelWithString: "")
    let arrow = NSImageView()
    /// Called on a click (mouse up inside after a press inside) and on VoiceOver's press.
    var onPress: (() -> Void)?
    /// Whether Reduce Motion is on: then the pill appears without fading in.
    var reduceMotion: @MainActor () -> Bool = { false }
    /// The pointer is over the pill (hover fill).
    private(set) var isHovered = false {
        didSet {
            if isHovered != oldValue {
                needsDisplay = true
            }
        }
    }

    /// The mouse went down on the pill and is still over it (press fill).
    private(set) var isPressed = false {
        didSet {
            if isPressed != oldValue {
                needsDisplay = true
            }
        }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        isHidden = true
        let font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize, weight: .medium)
        label.font = font
        label.textColor = .labelColor
        label.lineBreakMode = .byTruncatingTail
        label.maximumNumberOfLines = 1
        label.setAccessibilityElement(false)
        arrow.image = NSImage(
            systemSymbolName: TerminalNewOutputLayout.arrowSymbol, accessibilityDescription: nil
        )?.withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: font.pointSize, weight: .semibold))
        arrow.contentTintColor = .labelColor
        arrow.setAccessibilityElement(false)
        addSubview(label)
        addSubview(arrow)
        setTitle(TerminalNewOutputStrings.title, help: TerminalNewOutputStrings.help)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override var isFlipped: Bool {
        true
    }

    /// The label and the tooltip / accessibility help (renders set another language's).
    func setTitle(_ title: String, help: String) {
        label.stringValue = title
        toolTip = help
        setAccessibilityLabel(title)
        setAccessibilityHelp(help)
    }

    /// Shows (fading in unless Reduce Motion is on) or hides (at once, dropping hover and press). Nothing changes
    /// when it is already so, so a stream of output never restarts the fade.
    func setShown(_ shown: Bool) {
        guard shown == isHidden else {
            return
        }
        guard shown else {
            isHidden = true
            isHovered = false
            isPressed = false
            return
        }
        isHovered = isPointerInside
        guard !reduceMotion() else {
            alphaValue = 1
            isHidden = false
            return
        }
        alphaValue = 0
        isHidden = false
        NSAnimationContext.runAnimationGroup { context in
            context.duration = TerminalNewOutputLayout.fadeInDuration
            animator().alphaValue = 1
        }
    }

    // MARK: Drawing

    override func draw(_: NSRect) {
        let radius = bounds.height / 2
        NSColor.windowBackgroundColor.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill()
        if isPressed || isHovered {
            (isPressed ? NSColor.tertiarySystemFill : NSColor.quaternarySystemFill).setFill()
            NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill()
        }
        let inset = TerminalNewOutputLayout.borderWidth / 2
        let edge = NSBezierPath(
            roundedRect: bounds.insetBy(dx: inset, dy: inset), xRadius: radius - inset, yRadius: radius - inset
        )
        NSColor.separatorColor.setStroke()
        edge.lineWidth = TerminalNewOutputLayout.borderWidth
        edge.stroke()
    }

    // MARK: Layout

    /// Places the capsule at the bottom centre of `bounds` (a flipped host's), above `hint` when given (the image
    /// paste hint's frame), keeping `TerminalNewOutputLayout.margin` plus `sideInset` (the overlay scroller's width)
    /// clear on both sides; a host too narrow for the whole label truncates it.
    func place(in bounds: CGRect, above hint: CGRect?, sideInset: CGFloat) {
        let horizontal = TerminalNewOutputLayout.horizontalPadding
        let vertical = TerminalNewOutputLayout.verticalPadding
        let spacing = TerminalNewOutputLayout.arrowSpacing
        let arrowSize = arrow.image?.size ?? .zero
        // The cell's own measure (as the paste hint's), not `intrinsicContentSize`, which can come out narrower.
        let labelSize = label.cell?.cellSize(forBounds: NSRect(
            x: 0, y: 0, width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude
        )) ?? label.intrinsicContentSize
        let widest = bounds.width - 2 * (TerminalNewOutputLayout.margin + sideInset)
        let labelWidth = max(0, min(ceil(labelSize.width), widest - 2 * horizontal - spacing - arrowSize.width))
        let contentHeight = ceil(max(labelSize.height, arrowSize.height))
        let size = CGSize(
            width: labelWidth + spacing + ceil(arrowSize.width) + 2 * horizontal,
            height: contentHeight + 2 * vertical
        )
        let bottom = hint.map { $0.minY - TerminalNewOutputLayout.hintSpacing }
            ?? bounds.maxY - TerminalNewOutputLayout.margin
        frame = CGRect(x: bounds.midX - size.width / 2, y: bottom - size.height, width: size.width, height: size.height)
            .integral
        label.frame = CGRect(
            x: horizontal, y: vertical + (contentHeight - ceil(labelSize.height)) / 2,
            width: labelWidth, height: ceil(labelSize.height)
        )
        arrow.frame = CGRect(
            x: horizontal + labelWidth + spacing, y: vertical + (contentHeight - ceil(arrowSize.height)) / 2,
            width: ceil(arrowSize.width), height: ceil(arrowSize.height)
        )
    }

    // MARK: Mouse

    /// The pill itself takes every click inside it (not its label or arrow); hidden, none.
    override func hitTest(_ point: NSPoint) -> NSView? {
        !isHidden && frame.contains(point) ? self : nil
    }

    override func acceptsFirstMouse(for _: NSEvent?) -> Bool {
        true
    }

    override var acceptsFirstResponder: Bool {
        false
    }

    override var needsPanelToBecomeKey: Bool {
        false
    }

    override func mouseDown(with event: NSEvent) {
        isPressed = contains(event)
    }

    override func mouseDragged(with event: NSEvent) {
        isPressed = contains(event)
    }

    override func mouseUp(with event: NSEvent) {
        let pressed = isPressed && contains(event)
        isPressed = false
        if pressed {
            onPress?()
        }
    }

    override func mouseEntered(with _: NSEvent) {
        isHovered = !isHidden
    }

    override func mouseExited(with _: NSEvent) {
        isHovered = false
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas where area.owner === self {
            removeTrackingArea(area)
        }
        let options: NSTrackingArea.Options = [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect]
        addTrackingArea(NSTrackingArea(rect: .zero, options: options, owner: self, userInfo: nil))
    }

    /// The arrow over the pill, not the terminal's I-beam.
    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .arrow)
    }

    private func contains(_ event: NSEvent) -> Bool {
        bounds.contains(convert(event.locationInWindow, from: nil))
    }

    /// The pointer is over the pill now (read when it appears, so it shows hover without waiting for a move).
    private var isPointerInside: Bool {
        guard let window else {
            return false
        }
        return bounds.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
    }

    // MARK: Accessibility

    override func isAccessibilityElement() -> Bool {
        !isHidden
    }

    override func accessibilityRole() -> NSAccessibility.Role? {
        .button
    }

    override func accessibilityPerformPress() -> Bool {
        onPress?()
        return true
    }
}
