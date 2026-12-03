import Foundation
import LiveCheckCore

/// Screenshots of the copy's window only: `screencapture -l <window id> -o -x <path>`, never the whole screen. Needs no
/// focus and sends no input. Before the capture `CaptureGuard` must allow it: the copy frontmost (the strict combined
/// reading, `FrontmostAppReader`) and the window on screen; otherwise nothing is captured and the result carries the
/// skip reason (brief HARNESS3). A blank or one-colour result is kept but noted (`ScreenshotResult.blankNote`).
@MainActor
struct WindowScreenshotter {
    let pid: pid_t
    let identity: CopyIdentity
    let tools: ToolBox
    /// Background mode (LIVEFREE): captured while another app is frontmost, with a note when fully covered.
    var isBackground = false

    func capture(to url: URL, windowTitle: String? = nil) async -> ScreenshotResult {
        guard let window = WindowLocator.window(pid: pid, title: windowTitle) else {
            return ScreenshotResult(url: nil, note: "no on-screen window of pid \(pid) to capture")
        }
        let decision = CaptureGuard.decide(
            frontmostBundleID: FrontmostAppReader(identity: identity).frontmostBundleID,
            copyBundleID: identity.bundleID,
            windowIsOnScreen: window.isOnScreen,
            isBackground: isBackground
        )
        if case let .skip(reason) = decision {
            return ScreenshotResult(url: nil, note: reason)
        }
        do {
            let screencapture = try tools.tool("screencapture")
            _ = try await tools.shell.checked(screencapture, ["-l", String(window.id), "-o", "-x", url.path])
        } catch {
            return ScreenshotResult(url: nil, note: "screenshot failed: \(error.localizedDescription)")
        }
        do {
            let image = try PNGCodec.read(url)
            let blank = PixelUniformity.isBlankOrUniform(image)
            let notes = [blank ? ScreenshotResult.blankNote : nil, isBackground ? coveredNote(window) : nil]
            let note = notes.compactMap(\.self).joined(separator: "; ")
            return ScreenshotResult(url: url, note: note.isEmpty ? nil : note)
        } catch {
            return ScreenshotResult(url: url, note: "screenshot unreadable: \(error.localizedDescription)")
        }
    }

    /// Background mode: the note when no part of `window` showed (`WindowCoverage`).
    private func coveredNote(_ window: CopyWindow) -> String? {
        WindowCoverage.coveredNote(visibleShare: WindowLocator.visibleShare(of: window))
    }
}
