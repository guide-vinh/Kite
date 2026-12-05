import AppKit

/// Puts a restored project window back in full screen (MAXRESTORE): once per window, when its record says it was in
/// full screen at quit (`ProjectWindowRecord.isFullScreen`). It waits until the window is on screen (AppKit enters
/// full screen on the screen the window is on, so the window must be placed first), then asks AppKit to enter full
/// screen, as the green button does; `FullScreenFrameKeeper` then remembers the frame to come back to, as for a
/// user's full screen. A window already in full screen, or gone, is left alone.
@MainActor
final class FullScreenRestorer {
    private var task: Task<Void, Never>?

    /// Starts the restore of `window`, once; later calls do nothing.
    func restore(_ window: NSWindow) {
        guard task == nil else {
            return
        }
        task = Task { @MainActor [weak window] in
            for _ in 0 ..< Limits.fullScreenRestoreAttempts {
                guard let window, !window.styleMask.contains(.fullScreen) else {
                    return
                }
                if window.isVisible {
                    window.toggleFullScreen(nil)
                    return
                }
                do {
                    try await Task.sleep(for: Timing.fullScreenRestoreRetry)
                } catch {
                    return // Cancelled: the window went away.
                }
            }
        }
    }

    /// Stops a restore that has not happened yet.
    func cancel() {
        task?.cancel()
    }
}
