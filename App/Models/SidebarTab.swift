/// The sidebar's three views, switched by the segmented control (in this order).
enum SidebarTab: Sendable, Equatable, Hashable, CaseIterable {
    case files
    case changes
    /// Find in Files.
    case search
}
