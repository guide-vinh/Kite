import SwiftUI

/// The menu bar panel's session list (step 51): a header per project, then its rows. Its height comes from the fixed
/// row and header heights, up to `Layout.menuBarListMaxHeight`, past which it scrolls. A scrolling list shows that it
/// scrolls (`MenuBarScrollCue`): its bottom edge fades while rows lie below, its top edge once it is scrolled down,
/// each over `Layout.menuBarScrollFadeHeight`. The fades are an alpha mask, so they never take a click or a hover.
struct MenuBarSessionList: View {
    let snapshot: MenuBarSessionsSnapshot
    let now: ContinuousClock.Instant
    let actions: MenuBarSessionsActions
    @State private var offset: CGFloat = 0
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    private nonisolated static let space = "menuBar.sessionList"

    var body: some View {
        let viewport = min(contentHeight, scale.length(Layout.menuBarListMaxHeight))
        let cue = MenuBarScrollCue(offset: offset, contentHeight: contentHeight, viewportHeight: viewport)
        ScrollView(.vertical) {
            rows
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.frame(in: .named(Self.space)).minY
                } action: { minY in
                    offset = -minY
                }
        }
        .coordinateSpace(name: Self.space)
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: viewport)
        .mask { fadeMask(cue) }
    }

    private var rows: some View {
        VStack(spacing: 0) {
            ForEach(snapshot.groups) { group in
                header(group.projectName)
                ForEach(group.rows) { row in
                    MenuBarSessionRowView(row: row, now: now) {
                        actions.open(row)
                    }
                }
            }
        }
        .padding(.vertical, scale.length(Layout.menuBarSectionInset))
    }

    /// The list's whole height: the insets, a header per group, a row per session.
    private var contentHeight: CGFloat {
        let insets = 2 * scale.length(Layout.menuBarSectionInset)
        let headers = CGFloat(snapshot.groups.count) * scale.length(Layout.menuBarGroupHeaderHeight)
        return insets + headers + CGFloat(snapshot.rows.count) * scale.length(Layout.menuBarRowHeight)
    }

    /// Opaque, fading out at the edges `cue` names.
    private func fadeMask(_ cue: MenuBarScrollCue) -> some View {
        VStack(spacing: 0) {
            if cue.fadesTop {
                fade(from: .bottom, to: .top)
            }
            Rectangle()
            if cue.fadesBottom {
                fade(from: .top, to: .bottom)
            }
        }
    }

    private func fade(from start: UnitPoint, to end: UnitPoint) -> some View {
        LinearGradient(colors: [palette.label, palette.clear], startPoint: start, endPoint: end)
            .frame(height: scale.length(Layout.menuBarScrollFadeHeight))
    }

    private func header(_ name: String) -> some View {
        Text(verbatim: name)
            .uiFont(Typography.sectionHeader)
            .foregroundStyle(palette.secondaryLabel)
            .lineLimit(1)
            .truncationMode(.middle)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, scale.length(Layout.popupRowContentInset))
            .frame(height: scale.length(Layout.menuBarGroupHeaderHeight))
            .accessibilityAddTraits(.isHeader)
    }
}
