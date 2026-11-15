/// Where `ToolWindowsViewModel.focusFallback()` sent the keyboard: the active editor tab, or a shown tool window (the
/// terminal before the sidebar's shown segment).
enum FocusFallbackTarget: Sendable, Equatable {
    case editor
    case toolWindow(ToolWindow)
}
