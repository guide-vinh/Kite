import SwiftUI

/// One editor tab in the strip, styled like a terminal tab (`TerminalTabButton`): the file name (italic for the
/// preview tab), then a trailing control: the close button (on hover and on the active tab), or the unsaved-changes
/// dot, which turns into the close button on hover (as in VS Code and Xcode). The active tab has primary text and the
/// accent line on its bottom edge. Click activates, double-click keeps a preview tab open, middle-click closes,
/// right-click opens the tab menu; the tooltip is the project-relative path.
struct EditorTabButton: View {
    let tab: EditorTab
    let isActive: Bool
    /// Draws the separator on the leading edge (every tab but the first).
    let showsLeadingSeparator: Bool
    let help: String
    /// Shared by the strip's tabs so the accent indicator moves from tab to tab.
    let indicatorNamespace: Namespace.ID
    let menu: EditorTabContextMenu
    let onSelect: () -> Void
    let onKeepOpen: () -> Void
    let onClose: () -> Void
    let perform: (EditorTabContextAction) -> Void

    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.palette) private var palette
    @Environment(\.sidebarTypography) private var typography

    var body: some View {
        HStack(spacing: Layout.spacingMedium) {
            title
            Spacer(minLength: 0)
            trailingControl
        }
        .padding(.horizontal, Layout.editorTabHorizontalPadding)
        .frame(maxHeight: .infinity)
        .overlay(alignment: .leading) {
            if showsLeadingSeparator {
                palette.separator.frame(width: Layout.hairlineWidth)
            }
        }
        .overlay(alignment: .bottom) {
            if isActive {
                indicator
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .simultaneousGesture(TapGesture(count: 2).onEnded(onKeepOpen))
        .overlay {
            MiddleClickArea(action: onClose)
        }
        .onHover { hovering in
            withAnimation(Motion.hover(isHovering: hovering)) {
                isHovered = hovering
            }
        }
        .contextMenu {
            EditorTabContextMenuContent(menu: menu, perform: perform)
        }
        .help(Text(verbatim: help))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: accessibilityLabel))
        .accessibilityAddTraits(isActive ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, onSelect)
        .accessibilityAction(named: Text("editor.tab.menu.close", tableName: "Editor"), onClose)
    }

    private var title: some View {
        Text(verbatim: tab.fileName)
            .font(tab.isPreview ? typography.previewTabTitle : typography.secondary)
            .foregroundStyle(isActive ? palette.label : palette.secondaryLabel)
            .lineLimit(1)
            .truncationMode(.middle)
    }

    /// The close button, or the unsaved-changes dot in its place (the dot gives way to the button on hover).
    private var trailingControl: some View {
        ZStack {
            if showsDirtyDot {
                Circle()
                    .fill(palette.secondaryLabel)
                    .frame(width: Layout.editorDirtyDotSize, height: Layout.editorDirtyDotSize)
                    .accessibilityHidden(true)
            }
            closeButton
        }
        .frame(width: Layout.editorTabTrailingControlSize, height: Layout.editorTabTrailingControlSize)
    }

    private var closeButton: some View {
        Button(action: onClose) {
            Image(systemName: SymbolName.dismiss)
                .font(Typography.terminalTabClose)
                .foregroundStyle(palette.secondaryLabel)
        }
        .buttonStyle(.borderless)
        .opacity(showsCloseButton ? Layout.fullOpacity : Layout.hiddenOpacity)
        .allowsHitTesting(showsCloseButton)
        .accessibilityHidden(true) // The tab's named Close action.
        .help(Text("editor.tab.menu.close", tableName: "Editor"))
    }

    private var showsDirtyDot: Bool {
        tab.isDirty && !isHovered
    }

    private var showsCloseButton: Bool {
        tab.isDirty ? isHovered : (isActive || isHovered)
    }

    private var accessibilityLabel: String {
        EditorTabLabel.accessibilityLabel(fileName: tab.fileName, isPreview: tab.isPreview, isDirty: tab.isDirty)
    }

    /// The 2 pt accent line on the active tab's bottom edge; it slides between tabs (cross-fades with Reduce Motion).
    @ViewBuilder private var indicator: some View {
        let line = palette.accent
            .frame(height: Layout.terminalTabIndicatorHeight)
            .accessibilityHidden(true)
        if Motion.tabIndicatorMoves(reduceMotion: reduceMotion) {
            line.matchedGeometryEffect(id: Self.indicatorID, in: indicatorNamespace)
        } else {
            line.transition(.opacity)
        }
    }

    private static let indicatorID = "activeEditorTabIndicator"
}
