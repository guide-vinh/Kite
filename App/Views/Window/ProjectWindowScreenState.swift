/// What a project window's view remembers about its `NSWindow` between updates without redrawing: whether it is on
/// screen (the bell's "in view", reported only on occlusion changes).
@MainActor
final class ProjectWindowScreenState {
    var isOnScreen = true
}
