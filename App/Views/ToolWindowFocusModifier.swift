import AppKit
import SwiftUI

/// Keyboard focus of a sidebar tool window's list or field (`ToolWindowFocus`): takes focus when the tool window's
/// key asks for it (also once the view appears after being shown), reports focus changes, and returns focus to the
/// editor on Esc, unless an input method is composing text in the key window (Esc then cancels the composition).
struct ToolWindowFocusModifier: ViewModifier {
    let focus: ToolWindowFocus
    let isFocused: FocusState<Bool>.Binding

    func body(content: Content) -> some View {
        content
            .onKeyPress(.escape) {
                guard !TextInputComposition.isComposing(in: NSApp.keyWindow?.firstResponder), focus.escape() else {
                    return .ignored
                }
                return .handled
            }
            .onChange(of: isFocused.wrappedValue, initial: true) { _, focused in
                focus.report(focused)
            }
            .task(id: focus.request) {
                if focus.take() {
                    isFocused.wrappedValue = true
                }
            }
    }
}

extension View {
    /// Applies `ToolWindowFocusModifier`; put it after `.focused(isFocused)`.
    func toolWindowFocus(_ focus: ToolWindowFocus, isFocused: FocusState<Bool>.Binding) -> some View {
        modifier(ToolWindowFocusModifier(focus: focus, isFocused: isFocused))
    }
}
