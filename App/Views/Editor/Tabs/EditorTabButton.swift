import SwiftUI

/// One editor tab as a Floating Glass chip (spec §9, handoff 4), 28 pt high on the tab band: the file glyph (tinted in
/// the code colour on the selected chip), the file name (italic for the preview tab), then the close button (on hover
/// and on the selected chip) or the unsaved-changes dot, which turns into the close button on hover (as in VS Code and
/// Xcode). Selected = the raised chip with `Label` text at medium weight; rest = a faint `PanelStroke` outline
/// (`ChipRestEdge`, as the terminal pills: the close button's room reads as part of the chip, not a gap before the
/// next one); hover = `HoverFill`; pressed = sunk (`ChipState`). In a window that is not key only the marks dim; every
/// title is `SecondaryLabel` at full opacity (`TerminalPillTitleLook`). Click activates, double-click keeps a preview
/// tab open, middle-click closes, right-click opens the tab menu; the tooltip is the project-relative path, only while
/// it says more than the chip or the name is truncated (`HoverTooltip`, UX1-15). The hover is rechecked when the
/// strip's tabs change under a still pointer (UX1-08). When another tab in the window has the same name, the chip
/// shows a folder hint after the name in `SecondaryLabel` (`EditorTabFolderHint`), also read in the VoiceOver label;
/// the tooltip's path holds it too.
struct EditorTabButton: View {
    let tab: EditorTab
    let isActive: Bool
    let help: String
    /// The folder that tells this tab from others of the same name, or `nil`.
    var folderHint: String?
    /// Shared by the strip's chips so the raised plate moves from tab to tab.
    let chipNamespace: Namespace.ID
    let menu: EditorTabContextMenu
    let onSelect: () -> Void
    let onKeepOpen: () -> Void
    let onClose: () -> Void
    let perform: (EditorTabContextAction) -> Void

    @State private var isHovered = false
    @State private var isPressed = false
    /// The file name is cut at the chip's width.
    @State private var isTitleTruncated = false
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale
    @Environment(\.sidebarTypography) private var typography
    @Environment(\.controlActiveState) private var controlActiveState

    /// What the chip's plate shows.
    var chipState: ChipState {
        ChipState.resolve(isSelected: isActive, isHovered: isHovered, isPressed: isPressed)
    }

    var body: some View {
        // Only the marks (glyph, diff tag, dot / close button) dim with the window; the title keeps its contrast
        // (`TerminalPillTitleLook`, brief 43 Peer 5 item 7, the terminal pills' A2 rule).
        HStack(spacing: scale.length(Layout.editorTabChipInnerGap)) {
            glyph
                .dimmedWhenInactive(.tab(isSelected: isActive))
            HStack(spacing: scale.length(Layout.editorTabHintGap)) {
                title
                if let folderHint {
                    hint(folderHint)
                }
            }
            if tab.diff != nil {
                diffTag
                    .dimmedWhenInactive(.tab(isSelected: isActive))
            }
            Spacer(minLength: 0)
            trailingControl
                .dimmedWhenInactive(.tab(isSelected: isActive))
        }
        .padding(.leading, scale.length(Layout.editorTabChipLeadingPadding))
        .padding(.trailing, scale.length(Layout.editorTabChipTrailingPadding))
        .frame(height: scale.length(Layout.editorTabChipHeight))
        .background {
            ZStack {
                ChipPlate(state: chipState, isSelected: isActive, namespace: chipNamespace, surface: .band)
                ChipRestEdge(state: chipState) // As the terminal pills (UX2-02): a rest chip shows its extent.
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous))
        .onTapGesture(perform: onSelect)
        .simultaneousGesture(TapGesture(count: 2).onEnded(onKeepOpen))
        .chipPressTracking($isPressed)
        .rechecksHover($isHovered)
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
        .help(Text(verbatim: HoverTooltip.text(help, shown: shownTitle, isTruncated: isTitleTruncated) ?? ""))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: accessibilityLabel))
        .accessibilityAddTraits(isActive ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, onSelect)
        .accessibilityAction(named: Text("editor.tab.menu.close", tableName: "Editor"), onClose)
    }

    @ViewBuilder private var glyph: some View {
        if tab.diff != nil {
            Image(systemName: SymbolName.diffTab)
                .uiFont(Typography.diffTabGlyph)
                .foregroundStyle(isActive ? palette.asset(.statusModifiedText) : palette.secondaryLabel)
                .accessibilityHidden(true)
        } else {
            // The file-type table shared with the tree and Changes; only the selected chip shows the type's tint
            // (spec §7).
            let symbol = FileTypeSymbol.file(named: tab.displayURL.lastPathComponent)
            Image(systemName: symbol.symbolName)
                .uiFont(Typography.editorTabIcon)
                .foregroundStyle(palette.asset(isActive ? symbol.tint.asset : FileSymbolTint.neutral.asset))
                .accessibilityHidden(true)
        }
    }

    /// The "diff" tag after a diff tab's title (git spec §7); "session diff" for a session diff (FR-GIT-24).
    private var diffTag: some View {
        Text(tab.diff?.key.side.isSession == true ? "git.diff.sessionTag" : "git.diff.tag", tableName: "Git")
            .uiFont(Typography.diffTabTag)
            .foregroundStyle(palette.accentText)
            .padding(.horizontal, scale.length(Layout.diffTabTagPadding))
            .frame(height: scale.length(Layout.diffTabTagHeight))
            .background(palette.accentSoft, in: RoundedRectangle(cornerRadius: Layout.Radius.badge, style: .continuous))
            .fixedSize()
            .accessibilityHidden(true) // In the chip's label.
    }

    /// `Label` on the selected chip of the key window, `SecondaryLabel` otherwise, at full opacity: a title is never
    /// faded below the theme's secondary-text contrast in a window that is not key (`TerminalPillTitleLook`).
    private var title: some View {
        let look = TerminalPillTitleLook.resolve(isSelected: isActive, controlActiveState: controlActiveState)
        let font = typography.tabTitle(selected: isActive, isPreview: tab.isPreview)
        return Text(verbatim: tab.fileName)
            .font(font)
            .foregroundStyle(look.color(in: palette))
            .opacity(look.opacity)
            .lineLimit(1)
            .truncationMode(.tail)
            .readsTruncation(ideal: Text(verbatim: tab.fileName).font(font), into: $isTitleTruncated)
    }

    /// The folder hint after the name: `SecondaryLabel` at regular weight, cut before the name is
    /// (`Layout.editorTabHintPriority`).
    private func hint(_ text: String) -> some View {
        let look = TerminalPillTitleLook.resolve(isSelected: isActive, controlActiveState: controlActiveState)
        return Text(verbatim: text)
            .font(typography.tabTitle(selected: false, isPreview: false))
            .foregroundStyle(palette.secondaryLabel)
            .opacity(look.opacity)
            .lineLimit(1)
            .truncationMode(.head)
            .layoutPriority(Layout.editorTabHintPriority)
            .accessibilityHidden(true) // In the chip's label.
    }

    /// The text the chip shows: the name, and the folder hint when there is one.
    private var shownTitle: String {
        folderHint.map { "\(tab.fileName) \($0)" } ?? tab.fileName
    }

    /// The close button, or the unsaved-changes dot in its place (the dot gives way to the button on hover).
    private var trailingControl: some View {
        ZStack {
            if showsDirtyDot {
                Circle()
                    .fill(palette.railDirty)
                    .frame(
                        width: scale.length(Layout.editorDirtyDotSize),
                        height: scale.length(Layout.editorDirtyDotSize)
                    )
                    .accessibilityHidden(true)
            }
            closeButton
        }
        .frame(
            width: scale.length(Layout.editorTabTrailingControlSize),
            height: scale.length(Layout.editorTabTrailingControlSize)
        )
    }

    private var closeButton: some View {
        Button(action: onClose) {
            Image(systemName: SymbolName.dismiss)
                .uiFont(Typography.editorTabClose)
                .foregroundStyle(palette.secondaryLabel)
        }
        .buttonStyle(.borderless)
        // Keeps the tab row's animation out of the button's AppKit content, which otherwise stops a fraction of a
        // point off and draws the "×" off the pixel grid until the next change.
        .geometryGroup()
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
        let bundle = LocalizedBundle.bundle(for: locale)
        let label = EditorTabLabel.accessibilityLabel(
            fileName: tab.fileName, folderHint: folderHint, isPreview: tab.isPreview, isDirty: tab.isDirty,
            bundle: bundle, locale: locale
        )
        guard let diff = tab.diff else {
            return label
        }
        return diff.key.side.isSession
            ? DiffText.sessionTabAccessibilityLabel(label, bundle: bundle, locale: locale)
            : DiffText.tabAccessibilityLabel(label, bundle: bundle, locale: locale)
    }
}
