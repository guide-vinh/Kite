import AppKit
import QuartzCore

/// A floating panel of the Floating Glass shell (spec §3, §4): `content` inset by `insets` inside this view, clipped to
/// a `Layout.Radius.panel` rounded rectangle with a 1 pt inner `PanelStroke`, over two shadows (level 1): a contact
/// shadow (`ChipShadow`, `Elevation.panelContact`) and an ambient one (`PanelShadow`, `Elevation.panelResting`, or
/// `Elevation.panelFocused` while the keyboard focus is inside the panel, moving over `Timing.panelFocus`; instant
/// with Reduce Motion). High Contrast's shadow tokens are clear, so there only the stroke shows.
///
/// Built from layers so it stays cheap while the editor scrolls and the terminal streams:
/// - each shadow is drawn by its own empty sibling layer *below* the clipped one, with an explicit `shadowPath` (no
///   offscreen pass; the content is never rasterised for it);
/// - the content sits in a clip layer with `cornerRadius` + `masksToBounds` and the stroke as that layer's border
///   (drawn inside its bounds, over the content), so the terminal's and the editor's own layers keep drawing directly.
/// The outside of the panel is transparent: the shell's glass shows through. The panel's surface is drawn by its
/// content (the main column fills its whole pane, `WorkspaceView`).
///
/// With a `dragBandHeight`, the band from this view's top edge down to `dragBandHeight` below the panel's top (the
/// top gutter plus the title-bar row beside the panel) is a `WindowDragView` behind the panel, so the gutter around
/// the main column's top row moves the window like the row itself.
@MainActor
final class FloatingPanelView: NSView {
    let content: NSView
    var insets: NSEdgeInsets {
        didSet { needsLayout = true }
    }

    /// The inner border colour (the theme's `PanelStroke`), resolved in this view's appearance.
    var strokeColor: NSColor = .separatorColor {
        didSet { applyColors() }
    }

    /// The contact shadow's colour with its alpha (the theme's `ChipShadow`).
    var contactShadowColor: NSColor = .shadowColor {
        didSet { applyColors() }
    }

    /// The ambient shadow's colour with its alpha (the theme's `PanelShadow`).
    var ambientShadowColor: NSColor = .shadowColor {
        didSet { applyColors() }
    }

    /// Height of the window-drag band below the panel's top edge (0: no band; see the type's comment).
    var dragBandHeight: CGFloat = 0 {
        didSet { updateDragView() }
    }

    /// Whether the window's first responder is inside the panel (the focused elevation).
    private(set) var isFocused = false {
        didSet {
            if isFocused != oldValue {
                applyAmbientElevation(animated: true)
            }
        }
    }

    /// Whether motion is reduced (read when the focus changes; replaceable in tests).
    var reducesMotion: () -> Bool = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    private let contactShadowView = NSView()
    private let ambientShadowView = NSView()
    private let clipView = NSView()
    private var dragView: WindowDragView?
    private var firstResponderObservation: NSKeyValueObservation?

    init(content: NSView, insets: NSEdgeInsets) {
        self.content = content
        self.insets = insets
        super.init(frame: .zero)
        wantsLayer = true
        for view in [ambientShadowView, contactShadowView, clipView] {
            view.wantsLayer = true
            addSubview(view)
        }
        clipView.addSubview(content)
        clipView.layer?.masksToBounds = true
        clipView.layer?.cornerCurve = .continuous
        clipView.layer?.cornerRadius = Layout.Radius.panel
        clipView.layer?.borderWidth = Layout.panelStrokeWidth
        for layer in [contactShadowView.layer, ambientShadowView.layer] {
            layer?.shadowOpacity = 1
        }
        Self.apply(Elevation.panelContact, to: contactShadowView.layer)
        applyAmbientElevation(animated: false)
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
        clipView.frame = frame
        content.frame = clipView.bounds
        dragView?.frame = dragBandFrame
        for view in [contactShadowView, ambientShadowView] {
            view.frame = frame
            view.layer?.shadowPath = CGPath(
                roundedRect: view.bounds,
                cornerWidth: Layout.Radius.panel,
                cornerHeight: Layout.Radius.panel,
                transform: nil
            )
        }
    }

    /// The window-drag band in this view's coordinates: the full width, from the top edge to `dragBandHeight` below
    /// the panel's top.
    var dragBandFrame: NSRect {
        let height = min(bounds.height, insets.top + dragBandHeight)
        let originY = isFlipped ? 0 : bounds.height - height
        return NSRect(x: 0, y: originY, width: bounds.width, height: height)
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyColors()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        firstResponderObservation = window?.observe(\.firstResponder, options: [.initial, .new]) { [weak self] _, _ in
            MainActor.assumeIsolated {
                self?.updateFocus()
            }
        }
        updateFocus()
    }

    /// Re-reads whether the window's first responder is a view inside the panel.
    func updateFocus() {
        guard let responder = window?.firstResponder as? NSView else {
            isFocused = false
            return
        }
        isFocused = responder.isDescendant(of: clipView)
    }

    /// The layers take `CGColor`s, which do not follow the appearance: resolve them in this view's appearance.
    private func applyColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            clipView.layer?.borderColor = strokeColor.cgColor
            contactShadowView.layer?.shadowColor = contactShadowColor.cgColor
            ambientShadowView.layer?.shadowColor = ambientShadowColor.cgColor
        }
    }

    /// Sets the ambient shadow to the resting or focused level, moving to it over `Timing.panelFocus` when `animated`
    /// and motion is not reduced.
    private func applyAmbientElevation(animated: Bool) {
        guard let layer = ambientShadowView.layer else {
            return
        }
        let target = isFocused ? Elevation.panelFocused : Elevation.panelResting
        if animated, !reducesMotion() {
            let offset = CABasicAnimation(keyPath: "shadowOffset")
            offset.fromValue = NSValue(size: (layer.presentation() ?? layer).shadowOffset)
            let radius = CABasicAnimation(keyPath: "shadowRadius")
            radius.fromValue = (layer.presentation() ?? layer).shadowRadius
            let group = CAAnimationGroup()
            group.animations = [offset, radius]
            group.duration = Timing.panelFocus
            group.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            layer.add(group, forKey: Self.focusAnimationKey)
        } else {
            layer.removeAnimation(forKey: Self.focusAnimationKey)
        }
        Self.apply(target, to: layer)
    }

    private static let focusAnimationKey = "panelFocus"

    /// `shadow`'s offset (downward: negative in the layer's unflipped space) and radius on `layer`.
    private static func apply(_ shadow: ElevationShadow, to layer: CALayer?) {
        layer?.shadowOffset = CGSize(width: 0, height: -shadow.offsetY)
        layer?.shadowRadius = shadow.layerRadius
    }

    /// Adds the drag band behind the panel (below the shadows and the clip view) or removes it.
    private func updateDragView() {
        guard dragBandHeight > 0 else {
            dragView?.removeFromSuperview()
            dragView = nil
            return
        }
        if dragView == nil {
            let view = WindowDragView()
            addSubview(view, positioned: .below, relativeTo: ambientShadowView)
            dragView = view
        }
        needsLayout = true
    }
}
