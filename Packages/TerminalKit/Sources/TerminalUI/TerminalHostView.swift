import AppKit
import SwiftUI

/// Hosts a terminal session's `NSView` (owned by the session, never recreated here).
///
/// Copy, Paste and Select All reach the terminal view through the standard Edit menu and the responder chain
/// (`copy:`, `paste:`, `selectAll:` are implemented by the session view); no custom shortcuts are added.
public struct TerminalHostView: NSViewRepresentable {
    let hostedView: NSView?
    let isSelected: Bool
    /// Asked before the tab takes the keyboard on its own (shown, or its session view replaced): not while a card is
    /// open.
    let mayTakeFocus: @MainActor () -> Bool
    /// Whether the tab still belongs to this host's place, read at each update: SwiftUI may update a departing row's
    /// container once more with the values it was last built with (a tab moved to another pane, hosted by another
    /// `NSHostingView`). Shown then, that container would take the session's view back from the one showing it now.
    let isPlacedHere: @MainActor () -> Bool
    let onFocusChange: (Bool) -> Void

    /// - Parameters:
    ///   - hostedView: the session's view; `nil` shows nothing.
    ///   - isSelected: whether the terminal is the one in view; it takes the keyboard when shown.
    ///   - isPlacedHere: whether the tab is still in this host's place (read at each update; default: always).
    ///   - onFocusChange: called whenever the terminal view gains or loses first responder.
    public init(
        hostedView: NSView?,
        isSelected: Bool,
        mayTakeFocus: @escaping @MainActor () -> Bool,
        isPlacedHere: @escaping @MainActor () -> Bool = { true },
        onFocusChange: @escaping (Bool) -> Void
    ) {
        self.hostedView = hostedView
        self.isSelected = isSelected
        self.mayTakeFocus = mayTakeFocus
        self.isPlacedHere = isPlacedHere
        self.onFocusChange = onFocusChange
    }

    /// The container that holds the session's view.
    public func makeNSView(context _: Context) -> TerminalHostContainerView {
        TerminalHostContainerView()
    }

    /// Shows the current session view and passes on the focus callbacks.
    public func updateNSView(_ container: TerminalHostContainerView, context _: Context) {
        container.onFocusChange = onFocusChange
        container.mayTakeFocus = mayTakeFocus
        container.update(hostedView: hostedView, isSelected: isSelected && isPlacedHere())
    }
}
