import SwiftUI

/// A terminal tab in the editor area's strip (TERMTAB, ADR 2026-12-03): an editor chip (`EditorTabButton`'s size,
/// plate and states) holding the terminal glyph, the panel pill's state mark (`TerminalTabStateMark`: running dot,
/// agent badge, working ring, ended), the tab's title (`TerminalTab.displayTitle`, or the rename field), the lock and
/// bell / "needs you" marks (`TerminalTabAttentionMarks`), then the close button (on hover and on the active chip). The
/// bell flashes the chip as it flashes the pill. Click activates (the terminal takes the keyboard), double-click
/// renames, middle-click closes (Terminate / Cancel when a program runs, as in the panel), right-click opens the menu:
/// Rename Tab…, Show Terminals in Panel, Close Tab, Send to Coordinator….
struct EditorTerminalTabButton: View {
    let tab: TerminalTab
    let isActive: Bool
    let agent: TerminalAgentKind?
    let isRenaming: Bool
    let showsSecureInput: Bool
    /// The context menu's Send to Coordinator… (G9); `nil`: not offered.
    let sendToCoordinator: HubHandoffMenuEntry?
    let chipNamespace: Namespace.ID
    let actions: EditorTerminalTabActions

    @State private var isHovered = false
    @State private var isPressed = false
    @State private var isTitleTruncated = false
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.sidebarTypography) private var typography
    @Environment(\.controlActiveState) private var controlActiveState

    private var chipState: ChipState {
        ChipState.resolve(isSelected: isActive, isHovered: isHovered, isPressed: isPressed)
    }

    /// The full title when it is cut short, else nothing.
    private var tooltip: String {
        HoverTooltip.text(tab.title, shown: tab.displayTitle, isTruncated: isTitleTruncated) ?? ""
    }

    var body: some View {
        HStack(spacing: scale.length(Layout.editorTabChipInnerGap)) {
            Image(systemName: SymbolName.editorTerminalTab)
                .uiFont(Typography.editorTabIcon)
                .foregroundStyle(isActive ? palette.label : palette.secondaryLabel)
                .accessibilityHidden(true)
                .dimmedWhenInactive(.tab(isSelected: isActive))
            TerminalTabStateMark(tab: tab, agent: agent)
                .dimmedWhenInactive(.tab(isSelected: isActive))
            title
            TerminalTabAttentionMarks(tab: tab, showsSecureInput: showsSecureInput)
                .dimmedWhenInactive(.tab(isSelected: isActive))
            Spacer(minLength: 0)
            closeButton
                .dimmedWhenInactive(.tab(isSelected: isActive))
        }
        .padding(.leading, scale.length(Layout.editorTabChipLeadingPadding))
        .padding(.trailing, scale.length(Layout.editorTabChipTrailingPadding))
        .frame(height: scale.length(Layout.editorTabChipHeight))
        .background {
            ZStack {
                ChipPlate(state: chipState, isSelected: isActive, namespace: chipNamespace, surface: .band)
                ChipRestEdge(state: chipState)
                TerminalBellFlashOverlay(generation: tab.bell.flashGeneration, freezesAtPeak: false)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous))
        .onTapGesture(perform: actions.select)
        .simultaneousGesture(
            TapGesture(count: 2).onEnded(actions.beginRename),
            including: isRenaming ? .subviews : .all
        )
        .chipPressTracking($isPressed)
        .rechecksHover($isHovered)
        .overlay {
            MiddleClickArea(action: actions.close)
        }
        .onHover { hovering in
            withAnimation(Motion.hover(isHovering: hovering)) {
                isHovered = hovering
            }
        }
        .contextMenu { contextMenu }
        .help(Text(verbatim: tooltip))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isActive ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, actions.select)
        .accessibilityAction(named: Text("terminal.tab.rename", tableName: "Terminal"), actions.beginRename)
        .accessibilityAction(named: Text("terminal.layout.showInPanel", tableName: "Terminal"), actions.moveToPanel)
        .accessibilityAction(named: Text("terminal.menu.closeTab", tableName: "Terminal"), actions.close)
    }

    @ViewBuilder private var title: some View {
        let look = TerminalPillTitleLook.resolve(isSelected: isActive, controlActiveState: controlActiveState)
        let font = typography.tabTitle(selected: isActive, isPreview: false)
        if isRenaming {
            TerminalTabRenameField(
                initialName: tab.displayTitle,
                pointSize: typography.tabTitlePointSize,
                isEmphasized: isActive,
                onCommit: actions.commitRename,
                onCancel: actions.cancelRename
            )
        } else {
            Text(verbatim: tab.pillTitle(agent: agent))
                .font(font)
                .foregroundStyle(look.color(in: palette))
                .opacity(look.opacity)
                .lineLimit(1)
                .truncationMode(.tail)
                .readsTruncation(ideal: Text(verbatim: tab.pillTitle(agent: agent)).font(font), into: $isTitleTruncated)
                .accessibilityLabel(Text(verbatim: TerminalTabAccessibilityTitle.text(for: tab)))
        }
    }

    @ViewBuilder private var contextMenu: some View {
        Button(action: actions.beginRename) {
            Text("terminal.tab.rename", tableName: "Terminal")
        }
        Button(action: actions.moveToPanel) {
            Text("terminal.layout.showInPanel", tableName: "Terminal")
        }
        Button(action: actions.moveToOtherPane) {
            Text(actions.paneMove.title, tableName: "Editor")
        }
        .disabled(!actions.paneMove.isEnabled)
        Button(action: actions.close) {
            Text("terminal.menu.closeTab", tableName: "Terminal")
        }
        ReopenClosedTabMenuItem()
        if let sendToCoordinator {
            Divider()
            HubHandoffMenuItems(entry: sendToCoordinator)
        }
    }

    private var closeButton: some View {
        Button(action: actions.close) {
            Image(systemName: SymbolName.dismiss)
                .uiFont(Typography.editorTabClose)
                .foregroundStyle(palette.secondaryLabel)
        }
        .buttonStyle(.borderless)
        .geometryGroup() // As `EditorTabButton`: keeps the row's animation off the pixel grid of the "×".
        .frame(
            width: scale.length(Layout.editorTabTrailingControlSize),
            height: scale.length(Layout.editorTabTrailingControlSize)
        )
        .opacity(isActive || isHovered ? Layout.fullOpacity : Layout.hiddenOpacity)
        .allowsHitTesting(isActive || isHovered)
        .accessibilityHidden(true) // The chip's named Close action.
        .help(Text("terminal.menu.closeTab", tableName: "Terminal"))
    }
}
