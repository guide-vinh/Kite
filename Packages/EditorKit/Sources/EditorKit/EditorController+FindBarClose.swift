import AppKit

/// FIXBASICS (BASICS2 bug 6): Escape (or Done) in the find bar gives the keyboard back to the text, with the found
/// match still selected, as in TextEdit and Xcode. The bar is removed with the keyboard's field editor in it, and
/// AppKit then picks the next view of the window's key view loop, such as a terminal beside the editor: the match was
/// selected, but in an editor that no longer had the keyboard.
extension EditorController {
    /// Records, right before the bar closes, whether the keyboard was last reported in this editor (the bar's field
    /// included), and gives it back to the text view once the bar is gone.
    func observeFindBarClose() {
        let options: NSKeyValueObservingOptions = [.prior, .new]
        findBarObservation = scrollView.observe(\.isFindBarVisible, options: options) { [weak self] view, change in
            let isPrior = change.isPrior
            MainActor.assumeIsolated {
                self?.findBarVisibilityChanges(isPrior: isPrior, isVisible: view.isFindBarVisible)
            }
        }
    }

    private func findBarVisibilityChanges(isPrior: Bool, isVisible: Bool) {
        if isPrior {
            // The field editor has already left (Escape resigns it before the bar closes), and AppKit may have given
            // the keyboard to another view; the report of that move is still queued, so the last report tells.
            hadFocusBeforeFindBarClosed = isVisible && lastReportedFocus == true
            return
        }
        guard !isVisible, hadFocusBeforeFindBarClosed else {
            return
        }
        hadFocusBeforeFindBarClosed = false
        textView.window?.makeFirstResponder(textView)
    }
}
