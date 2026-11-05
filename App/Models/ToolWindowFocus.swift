/// What a sidebar tool window's view needs for keyboard focus (`ToolWindowFocusModifier`): the current focus request
/// (a task identity), taking it, reporting focus changes and Esc. Built by
/// `ToolWindowsViewModel.focus(for:)`.
struct ToolWindowFocus {
    /// Grows with each focus request of the tool window.
    let request: Int
    /// `true` once per new request (the view then focuses itself).
    let take: @MainActor () -> Bool
    /// The view's list or field gained (`true`) or lost (`false`) keyboard focus.
    let report: @MainActor (Bool) -> Void
    /// Esc: focus the editor; `false` when there is none (the key is left to the view).
    let escape: @MainActor () -> Bool
}
