/// `DockBadgeShowing` for the hosted test app (`AppEnvironment` under test): never touches the Dock.
@MainActor
final class InertDockBadge: DockBadgeShowing {
    func show(count _: Int) {}
}
