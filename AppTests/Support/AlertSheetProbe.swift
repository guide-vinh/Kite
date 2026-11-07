import AppKit
import Foundation
import Testing

/// Drives a SwiftUI `confirmationDialog` shown as an `NSAlert` sheet on a real window the way a user does: it waits
/// for the sheet, presses one of its buttons and waits for the sheet to be gone.
///
/// It also records every sheet end on the window that SwiftUI performed from inside a render pass
/// (`NSHostingView.layout` → `AppKitDialogBridge`). That happens when a test answers the dialog through the view model
/// while the alert is still up: SwiftUI then orders the alert out during layout, and the sheet's close animation runs
/// a nested run loop inside the display cycle. That crashes the test host in `UC::DriverCore::continueProcessing`
/// (SIGSEGV, brief 34) in most such closes. When the alert's own button is pressed, AppKit closes the sheet
/// from the button's action instead. The check reads private frame names, so a renamed frame can only hide such an
/// end (a missed check), never report a false one.
@MainActor
final class AlertSheetProbe {
    private let window: NSWindow
    /// Set once in `init`; read again only by `deinit`.
    private nonisolated(unsafe) var observer: (any NSObjectProtocol)?
    /// Sheet ends that SwiftUI performed from inside a render pass.
    private(set) var endsFromRender = 0

    init(window: NSWindow) {
        self.window = window
        observer = NotificationCenter.default.addObserver(
            forName: NSWindow.didEndSheetNotification, object: window, queue: nil
        ) { [weak self] _ in
            let stack = Thread.callStackSymbols.joined(separator: "\n")
            let fromRender = stack.contains("AppKitDialogBridge") && stack.contains("NSHostingView")
            MainActor.assumeIsolated {
                if fromRender {
                    self?.endsFromRender += 1
                }
            }
        }
    }

    deinit {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    /// Waits for the alert sheet, presses its button titled `title` and waits until the sheet is gone.
    func press(_ title: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
        let isUp = await Poll.until { self.window.attachedSheet != nil }
        #expect(isUp, "the alert is up", sourceLocation: sourceLocation)
        let sheet = try #require(window.attachedSheet, sourceLocation: sourceLocation)
        let button = try #require(
            Self.buttons(in: sheet.contentView).first { $0.title == title },
            "the alert has a \(title) button",
            sourceLocation: sourceLocation
        )
        button.performClick(nil)
        let isGone = await Poll.until { self.window.attachedSheet == nil }
        #expect(isGone, "the alert is gone", sourceLocation: sourceLocation)
    }

    private static func buttons(in view: NSView?) -> [NSButton] {
        guard let view else {
            return []
        }
        if let button = view as? NSButton {
            return [button]
        }
        return view.subviews.flatMap { buttons(in: $0) }
    }
}
