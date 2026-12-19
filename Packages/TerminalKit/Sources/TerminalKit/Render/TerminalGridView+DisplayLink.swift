import AppKit

/// The display link that takes the engine's frames: paused while there is nothing to draw, woken by output.
extension TerminalGridView {
    /// The display link is paused (nothing to draw). Read by tests.
    var isDisplayLinkPaused: Bool {
        displayLink?.isPaused ?? true
    }

    func startDisplayLink() {
        linkTarget.view = self
        let link = displayLink(target: linkTarget, selector: #selector(TerminalDisplayLinkTarget.tick(_:)))
        link.isPaused = true
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    /// The engine has output (one coalesced wake): wake the display link, then let the owner read host changes.
    func outputDidArrive() {
        displayLink?.isPaused = false
        onWake?()
    }

    func pauseDisplayLink() {
        displayLink?.isPaused = true
    }
}
