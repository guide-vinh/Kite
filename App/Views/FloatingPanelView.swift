import AppKit

/// A floating panel of the Floating Glass shell: `content` inset by `insets` inside this view, clipped to a rounded
/// rectangle with a hairline border, over a soft shadow (`Layout+Shell`, provisional values).
///
/// Built from layers so it stays cheap while the editor scrolls and the terminal streams:
/// - the shadow is drawn by its own empty layer with an explicit `shadowPath` (no offscreen pass, and the content is
///   never rasterised for it);
/// - the content sits in a clip layer with `cornerRadius` + `masksToBounds` and the border on that layer (drawn over
///   the content), so SwiftTerm's and the editor's own layers keep drawing directly.
/// The outside of the panel is transparent: the shell's glass behind the split view shows through.
@MainActor
final class FloatingPanelView: NSView {
    let content: NSView
    var insets: NSEdgeInsets {
        didSet { needsLayout = true }
    }

    /// The border colour (the theme's `Separator`), resolved in this view's appearance.
    var borderColor: NSColor = .separatorColor {
        didSet { applyColors() }
    }

    /// The shadow colour with its alpha (the theme's `PanelShadow`), resolved in this view's appearance.
    var shadowColor: NSColor = .shadowColor {
        didSet { applyColors() }
    }

    private let shadowView = NSView()
    private let clipView = NSView()

    init(content: NSView, insets: NSEdgeInsets) {
        self.content = content
        self.insets = insets
        super.init(frame: .zero)
        wantsLayer = true
        for view in [shadowView, clipView] {
            view.wantsLayer = true
            addSubview(view)
        }
        clipView.addSubview(content)
        clipView.layer?.masksToBounds = true
        clipView.layer?.cornerCurve = .continuous
        clipView.layer?.cornerRadius = Layout.shellPanelCornerRadius
        clipView.layer?.borderWidth = Layout.shellPanelHairlineWidth
        shadowView.layer?.shadowOpacity = Layout.shellPanelsHaveShadow ? 1 : 0
        shadowView.layer?.shadowRadius = Layout.shellPanelShadowRadius
        shadowView.layer?.shadowOffset = CGSize(width: 0, height: -Layout.shellPanelShadowOffsetY)
        applyColors()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    /// The panel's rectangle in this view's coordinates (the bounds minus `insets`).
    var panelFrame: NSRect {
        let width = max(0, bounds.width - insets.left - insets.right)
        let height = max(0, bounds.height - insets.top - insets.bottom)
        let originY = isFlipped ? insets.top : insets.bottom
        return NSRect(x: insets.left, y: originY, width: width, height: height)
    }

    override func layout() {
        super.layout()
        let frame = panelFrame
        shadowView.frame = frame
        clipView.frame = frame
        content.frame = clipView.bounds
        shadowView.layer?.shadowPath = CGPath(
            roundedRect: shadowView.bounds,
            cornerWidth: Layout.shellPanelCornerRadius,
            cornerHeight: Layout.shellPanelCornerRadius,
            transform: nil
        )
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyColors()
    }

    /// The layers take `CGColor`s, which do not follow the appearance: resolve them in this view's appearance.
    private func applyColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            clipView.layer?.borderColor = borderColor.cgColor
            shadowView.layer?.shadowColor = shadowColor.cgColor
        }
    }
}
