import AppKit

/// A capture of the demo window as the screen composites it (`DemoTestWindow.writePNGs`), and the view it is of.
struct DemoCapture {
    let image: NSBitmapImageRep
    let frameView: NSView
}
