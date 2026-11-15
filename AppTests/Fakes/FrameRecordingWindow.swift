import AppKit

/// A window that records every `setFrame(_:display:)` call (the frame and the `display` flag), then applies it.
final class FrameRecordingWindow: NSWindow {
    struct FrameCall: Equatable {
        let frame: NSRect
        let display: Bool
    }

    private(set) var frameCalls: [FrameCall] = []

    convenience init(frame: NSRect) {
        self.init(contentRect: frame, styleMask: [.titled, .resizable], backing: .buffered, defer: true)
        isReleasedWhenClosed = false
        setFrame(frame, display: false)
        frameCalls = []
    }

    override func setFrame(_ frameRect: NSRect, display flag: Bool) {
        frameCalls.append(FrameCall(frame: frameRect, display: flag))
        super.setFrame(frameRect, display: flag)
    }
}
