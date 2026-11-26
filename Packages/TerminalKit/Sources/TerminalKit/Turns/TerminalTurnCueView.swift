import AppKit

/// The row cue of Previous / Next Agent Turn (G7, FR-TERM-104): for a moment after a jump, the turn's row is tinted
/// with the system accent colour (`controlAccentColor`, resolved for the view's appearance, so it follows light, dark
/// and the user's accent), so the eye finds it without a hover or a click. It shows for
/// `TerminalKitTiming.agentTurnCueHold`, then fades out over `agentTurnCueFade` (at once with Reduce Motion). It takes
/// no clicks (`hitTest` returns nil) and never the focus.
@MainActor
final class TerminalTurnCueView: NSView {
    /// Reduce Motion: the cue disappears without a fade.
    var reduceMotion: @MainActor () -> Bool = { false }
    /// The absolute line the cue marks while shown (the owner places it as the view scrolls); `nil` when hidden.
    private(set) var line: Int?
    private var hideTask: Task<Void, Never>?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override var isFlipped: Bool {
        true
    }

    override var acceptsFirstResponder: Bool {
        false
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    /// Shows the cue over `rowRect` for absolute `line`, restarting its timer.
    func show(line: Int, rowRect: CGRect) {
        self.line = line
        place(rowRect: rowRect)
        layer?.removeAllAnimations()
        alphaValue = 1
        isHidden = false
        hideTask?.cancel()
        hideTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: TerminalKitTiming.agentTurnCueHold)
            } catch {
                return // A newer cue took over.
            }
            self?.fadeOut()
        }
    }

    /// Moves the shown cue to `rowRect`, or hides it when its row left the view (`nil`).
    func place(rowRect: CGRect?) {
        guard let rowRect else {
            hide()
            return
        }
        if frame != rowRect {
            frame = rowRect
            needsDisplay = true
        }
    }

    /// Hides the cue at once.
    func hide() {
        hideTask?.cancel()
        hideTask = nil
        line = nil
        isHidden = true
    }

    /// The tint over the whole row, in the view's appearance (AppKit sets it for `draw`). No bar at the row's edge: the
    /// grid's first column starts at the view's edge, so a bar would cover the first glyph (the agent's `>`).
    override func draw(_: NSRect) {
        NSColor.controlAccentColor.withAlphaComponent(TerminalTurnCueLayout.bandAlpha).setFill()
        bounds.fill(using: .sourceOver)
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    private func fadeOut() {
        guard !reduceMotion() else {
            hide()
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = TerminalTurnCueLayout.fadeSeconds
            animator().alphaValue = 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.alphaValue == 0 else {
                    return // A new cue was shown during the fade.
                }
                self.hide()
            }
        }
    }
}
