import SwiftUI

/// The menu bar panel's session list (steps 51, 52): a header per project, "project · branch" (left out when it would
/// only repeat its one row, `MenuBarSessionGroup.showsHeader`; a hairline then parts it from the group above, and the
/// row then shows the branch), then its rows. Its height
/// comes from the fixed row, header and divider heights, up to `Layout.menuBarListMaxHeight`, past which it scrolls. A
/// scrolling list shows that it scrolls (`MenuBarScrollCue`): its bottom edge fades while rows lie below, its top edge
/// once it is scrolled down, each over `Layout.menuBarScrollFadeHeight`. The fades are an alpha mask, so they never
/// take a click or a hover.
///
/// **Keyboard:** the list takes the panel's keyboard when it opens; ↓ and ↑ move the focus between the rows
/// (`MenuBarRowNavigation`; the focused row shows the hover plate with its ring and scrolls to the middle, clear of the
/// fades), Return and Space open the focused row. With macOS keyboard navigation Tab and ⇧Tab also move by one row: the
/// row is the one Tab stop, its button takes no focus of its own. Esc is the panel's (`MenuBarSessionsPanel`).
struct MenuBarSessionList: View {
    let snapshot: MenuBarSessionsSnapshot
    let now: ContinuousClock.Instant
    let actions: MenuBarSessionsActions
    @State private var offset: CGFloat = 0
    @FocusState private var isListFocused: Bool
    @FocusState private var focusedRow: UUID?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private nonisolated static let space = "menuBar.sessionList"

    var body: some View {
        let viewport = min(contentHeight, scale.length(Layout.menuBarListMaxHeight))
        let cue = MenuBarScrollCue(offset: offset, contentHeight: contentHeight, viewportHeight: viewport)
        ScrollViewReader { proxy in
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
            .onChange(of: focusedRow) { _, id in
                if let id {
                    proxy.scrollTo(id, anchor: .center)
                }
            }
        }
        .focusable()
        .focusEffectDisabled()
        .focused($isListFocused)
        .onAppear { isListFocused = true }
        .onKeyPress(.downArrow) { move(.down) }
        .onKeyPress(.upArrow) { move(.up) }
        .onKeyPress(keys: [.return, .space]) { _ in openFocusedRow() }
    }

    private var rows: some View {
        VStack(spacing: 0) {
            ForEach(Array(snapshot.groups.enumerated()), id: \.element.id) { index, group in
                if group.showsHeader {
                    header(group)
                } else if snapshot.showsDivider(at: index) {
                    divider
                }
                ForEach(group.rows) { row in
                    MenuBarSessionRowView(
                        row: row, branch: group.rowBranch, now: now, isFocused: focusedRow == row.id
                    ) {
                        actions.open(row)
                    }
                    .focusable()
                    .focusEffectDisabled()
                    .focused($focusedRow, equals: row.id)
                    .id(row.id)
                }
            }
        }
        .padding(.vertical, scale.length(Layout.menuBarSectionInset))
    }

    /// The list's whole height: the insets, a header per group that shows one, a divider per group that follows
    /// another without a header, a row per session.
    private var contentHeight: CGFloat {
        let insets = 2 * scale.length(Layout.menuBarSectionInset)
        let headers = CGFloat(snapshot.headerCount) * scale.length(Layout.menuBarGroupHeaderHeight)
        let dividers = CGFloat(snapshot.dividerCount) * scale.length(Layout.menuBarGroupDividerHeight)
        return insets + headers + dividers + CGFloat(snapshot.rows.count) * scale.length(Layout.menuBarRowHeight)
    }

    private func move(_ move: MenuBarRowNavigation.Move) -> KeyPress.Result {
        let ids = snapshot.rows.map(\.id)
        guard let target = MenuBarRowNavigation.target(from: focusedRow, move: move, in: ids) else {
            return .ignored
        }
        focusedRow = target
        return .handled
    }

    private func openFocusedRow() -> KeyPress.Result {
        guard let focusedRow, let row = snapshot.rows.first(where: { $0.id == focusedRow }) else {
            return .ignored
        }
        actions.open(row)
        return .handled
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

    /// A hairline between groups, inset as the rows' text.
    private var divider: some View {
        Rectangle()
            .fill(palette.separator)
            .frame(height: Layout.panelStrokeWidth)
            .padding(.horizontal, scale.length(Layout.popupRowContentInset))
            .frame(height: scale.length(Layout.menuBarGroupDividerHeight))
            .accessibilityHidden(true)
    }

    /// "project · branch" (`MenuBarSessionGroup.headerBranch`): the project name first (cut in its middle only when
    /// it alone is too wide), then the branch in what is left, at most `Layout.menuBarHeaderBranchMaxWidth`, cut at
    /// its end. One line, so the header's height stays `Layout.menuBarGroupHeaderHeight`. VoiceOver reads the name.
    private func header(_ group: MenuBarSessionGroup) -> some View {
        MenuBarBranchLineLayout(
            gap: 0, minWidth: scale.length(Layout.menuBarBranchMinWidth),
            maxWidth: scale.length(Layout.menuBarHeaderBranchMaxWidth)
        ) {
            Text(verbatim: group.projectName)
                .lineLimit(1)
                .truncationMode(.middle)
            if let branch = group.headerBranch {
                MenuBarBranchText(
                    branch: branch, separator: MenuBarRowText.headerSeparator(bundle: bundle, locale: locale),
                    font: Typography.sectionHeader, color: palette.secondaryLabel
                )
            }
        }
        .uiFont(Typography.sectionHeader)
        .foregroundStyle(palette.secondaryLabel)
        .padding(.horizontal, scale.length(Layout.popupRowContentInset))
        .frame(height: scale.length(Layout.menuBarGroupHeaderHeight))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: group.projectName))
        .accessibilityAddTraits(.isHeader)
    }
}
