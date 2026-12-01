import Foundation

/// The rail's width (collapsed / expanded) and reordering: drag and drop, the context menu's and VoiceOver's Move Up /
/// Move Down with VoiceOver's announcement (project rail spec §1, §3, §5); a worktree group moves as one (G5-C).
extension ProjectRailViewModel {
    private static let table = "ProjectRail"

    // MARK: Width

    func toggleExpanded() {
        setExpanded(!isExpanded)
    }

    /// Whether a window draws the rail expanded: `isExpanded`, unless the window forces it collapsed
    /// (`\.projectRailForcesCollapsed`, a maximized terminal).
    func showsExpanded(forcedCollapsed: Bool) -> Bool {
        isExpanded && !forcedCollapsed
    }

    /// The rail's own width at the UI text size `scale`: 212 pt expanded; collapsed, as wide as the traffic lights
    /// need (`Layout.projectRailCollapsedWidth(at:)`, 76 pt at every size today) (always collapsed with
    /// `forcedCollapsed`).
    func railWidth(at scale: UIScale, forcedCollapsed: Bool = false) -> CGFloat {
        showsExpanded(forcedCollapsed: forcedCollapsed)
            ? scale.length(Layout.projectRailExpandedWidth)
            : Layout.projectRailCollapsedWidth(at: scale)
    }

    /// The scale a collapsed tile is drawn and laid out at (`Layout.projectRailTileScale(at:)`); expanded rows stay at
    /// `scale`.
    func tileScale(at scale: UIScale, forcedCollapsed: Bool = false) -> UIScale {
        showsExpanded(forcedCollapsed: forcedCollapsed) ? scale : Layout.projectRailTileScale(at: scale)
    }

    /// The width the rail takes before the sidebar column, in either state (no edge: the rail sits on the glass).
    func columnWidth(at scale: UIScale, forcedCollapsed: Bool = false) -> Double {
        Double(railWidth(at: scale, forcedCollapsed: forcedCollapsed))
    }

    /// A project window's minimum width at `scale`: `Layout.windowMinWidth` (sized for the collapsed rail) plus what
    /// the expanded rail takes beyond it, so the rail, the sidebar's and the main area's minimums all fit (brief 28b
    /// fix round 1).
    func windowMinWidth(at scale: UIScale) -> CGFloat {
        scale.length(Layout.windowMinWidth) + railWidth(at: scale) - Layout.projectRailCollapsedWidth(at: scale)
    }

    // MARK: Drag and drop

    /// A tile's drag began; replaces any earlier drag that never reached a rail drop.
    func beginDrag(_ url: URL) {
        draggedProject = url
    }

    /// Something carrying the plain-text `payload` (nil when it could not be loaded) was dropped into `slot`
    /// (`ProjectRailDropTarget`). Moves the dragged tile there and persists the order only when the payload is that
    /// tile's path key. `.onDrag` has no end callback, so after a rail drag that ended off the rail `draggedProject`
    /// is stale: any other payload (text dropped from elsewhere) does nothing. Either way the drag is over.
    /// Returns whether the payload was the dragged tile's (brief 28b fix round 3).
    @discardableResult
    func dropDragged(atSlot slot: Int, payload: String?) -> Bool {
        guard let url = draggedProject else {
            return false
        }
        draggedProject = nil
        guard payload == ProjectAvatarColor.pathKey(of: url) else {
            logger.info("Project rail: dropped item is not the dragged tile; ignored")
            return false
        }
        move(url, toSlot: slot)
        return true
    }

    /// Moves the project to `slot`; its own place does nothing.
    func move(_ url: URL, toSlot slot: Int) {
        let urls = source.openProjectURLs
        guard let index = urls.firstIndex(of: url) else {
            return
        }
        let offset = ProjectRailDropTarget.offset(from: index, toSlot: slot, count: urls.count)
        guard offset != 0 else {
            return
        }
        logger.info("Project rail: project dragged to a new position")
        source.moveProject(url, by: offset)
    }

    // MARK: Move Up / Move Down

    /// The context menu's and VoiceOver's move items of `url` (`ProjectRailGroupMove.items`); `groups` is the rail as
    /// drawn (`ProjectRailGroupMove.groups(of:)`).
    func moveItems(for url: URL, in groups: [[URL]]) -> [ProjectRailMoveItem] {
        ProjectRailGroupMove.items(for: url, in: groups)
    }

    /// Moves `url`'s group one group up (`offset` < 0) or down, as one, past the neighbouring tile or group: its top
    /// tile goes right before or after that group's top tile in rail order, and its children follow it as drawn. A
    /// child, or a group at that end, does nothing. Returns whether the rail order changed.
    @discardableResult
    func move(_ url: URL, by offset: Int, in groups: [[URL]]) -> Bool {
        let urls = source.openProjectURLs
        guard let neighbour = ProjectRailGroupMove.neighbour(of: url, by: offset, in: groups),
              let index = urls.firstIndex(of: url), let other = urls.firstIndex(of: neighbour)
        else {
            return false
        }
        let slot = other < index ? other : other + 1
        let railOffset = ProjectRailDropTarget.offset(from: index, toSlot: slot, count: urls.count)
        guard railOffset != 0 else {
            return false
        }
        logger.info("Project rail: project moved by a menu or accessibility action")
        source.moveProject(url, by: railOffset)
        return source.openProjectURLs != urls
    }

    // MARK: Accessibility

    /// VoiceOver's Move Up / Move Down: moves the group (`move(_:by:in:)`), then announces the tile's new place as
    /// drawn. Where nothing moves nothing is announced (the actions are not offered there).
    func accessibilityMove(_ url: URL, by offset: Int, in groups: [[URL]]) {
        let position = ProjectRailGroupMove.position(afterMoving: url, by: offset, in: groups)
        guard move(url, by: offset, in: groups), let position else {
            return
        }
        announcer.announce(Self.moveAnnouncement(name: url.lastPathComponent, position: position))
    }

    /// "Moved Kite to position 2" (`position` is 1-based).
    static func moveAnnouncement(
        name: String,
        position: Int,
        bundle: Bundle = .main,
        locale: Locale = .current
    ) -> String {
        String(
            localized: "projectRail.announcement.moved", defaultValue: "Moved \(name) to position \(position)",
            table: table, bundle: bundle, locale: locale
        )
    }
}
