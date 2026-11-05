import AppKit
import SwiftUI

/// An invisible AppKit view that remembers the window's first responder when it joins the window — the view the
/// keyboard was in before a popup's SwiftUI field took it — and hands `install` the action that gives the keyboard
/// back (`FocusRestoringAnchorView.restorePreviousFocus()`). The Find in Files popup puts it behind its card; its
/// view model calls the action when it closes.
struct FocusRestoringAnchor: NSViewRepresentable {
    let install: (@escaping @MainActor () -> Void) -> Void

    func makeNSView(context _: Context) -> FocusRestoringAnchorView {
        let view = FocusRestoringAnchorView()
        install { [weak view] in
            view?.restorePreviousFocus()
        }
        return view
    }

    func updateNSView(_: FocusRestoringAnchorView, context _: Context) {}
}
