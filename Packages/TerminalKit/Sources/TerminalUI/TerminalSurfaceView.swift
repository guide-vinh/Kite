import SwiftUI

/// Shows a `TerminalSurface`: its terminal inside the chrome the host draws around it (or the package default).
///
/// The terminal's `NSView` belongs to the session and is never recreated here; switching what is shown keeps it.
public struct TerminalSurfaceView<Chrome: View>: View {
    private let surface: TerminalSurface
    private let isSelected: Bool
    private let mayTakeFocus: @MainActor () -> Bool
    private let isPlacedHere: @MainActor () -> Bool
    private let onFocusChange: (Bool) -> Void
    private let chrome: (TerminalSurfaceContent) -> Chrome

    /// - Parameters:
    ///   - isSelected: whether the terminal is the one in view; it takes the keyboard when shown.
    ///   - mayTakeFocus: asked before the terminal takes the keyboard on its own.
    ///   - isPlacedHere: whether the tab is still in this view's place, read at each update (`TerminalHostView`).
    ///   - onFocusChange: called whenever the terminal view gains or loses first responder.
    ///   - chrome: draws the content: the terminal, or the error in its place, and the exit state.
    public init(
        surface: TerminalSurface,
        isSelected: Bool,
        mayTakeFocus: @escaping @MainActor () -> Bool,
        isPlacedHere: @escaping @MainActor () -> Bool = { true },
        onFocusChange: @escaping (Bool) -> Void,
        @ViewBuilder chrome: @escaping (TerminalSurfaceContent) -> Chrome
    ) {
        self.surface = surface
        self.isSelected = isSelected
        self.mayTakeFocus = mayTakeFocus
        self.isPlacedHere = isPlacedHere
        self.onFocusChange = onFocusChange
        self.chrome = chrome
    }

    /// The chrome around the surface's terminal, error and exit state.
    public var body: some View {
        chrome(TerminalSurfaceContent(
            terminal: TerminalHostView(
                hostedView: surface.hostedView, isSelected: isSelected, mayTakeFocus: mayTakeFocus,
                isPlacedHere: isPlacedHere, onFocusChange: onFocusChange
            ),
            error: surface.error,
            exitStatus: surface.exitStatus
        ))
    }
}

/// The surface view with the package default chrome.
public extension TerminalSurfaceView where Chrome == TerminalSurfaceDefaultChrome {
    /// The surface with the package default chrome (system colors, the package's strings): the terminal padded, the
    /// error with Try Again, an exit bar with Restart. `isFocused` follows the terminal view's first responder state.
    init(surface: TerminalSurface, isFocused: Binding<Bool>) {
        self.init(
            surface: surface, isSelected: true, mayTakeFocus: { true },
            onFocusChange: { isFocused.wrappedValue = $0 }
        ) { content in
            TerminalSurfaceDefaultChrome(content: content, onRestart: { surface.restart() })
        }
    }
}
