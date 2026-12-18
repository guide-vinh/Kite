import SwiftUI

/// The branch under the project name, the one way to the branch popup (git spec §1): 22 pt, `BranchButtonContent` on
/// the plate of `BranchButtonPlateState`. Space or ↩ opens it with keyboard focus. Not a repository: the same line, but
/// no button. While the status is unknown (`nil`) it keeps its height, empty, so the navigator does not move when it
/// arrives. One accessibility element; the full text is also the tooltip, only while the line gives something up
/// (`HoverTooltip`, UX1-15). The pointing hand comes from a cursor rect (`PointingHandCursorArea`, UX1-13). Dims to 0.6
/// in an inactive window.
struct SidebarBranchButton: View {
    let line: SidebarBranchLine?
    let popup: BranchPopupViewModel
    /// Opens or closes the popup under the rule of every card (`WorkspaceViewModel.toggleBranches`).
    let toggle: @MainActor () -> Void
    @FocusState private var isFocused: Bool
    @State private var isHovered = false
    /// The line shows less than all of itself (`BranchLineFit` gave something up).
    @State private var isTruncated = false
    @Environment(\.branchButtonPlateOverride) private var plateOverride
    @Environment(\.uiScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if let line, line.isInteractive {
                button(line)
            } else if let line {
                content(line, isSwitching: false)
                    .help(Text(verbatim: tooltip(line)))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: line.accessibilityLabel))
            } else {
                // FLAKE0120: the status is not known yet. Without a view here the Group is empty, the frame below
                // applies to nothing, and the header grew by 15 pt when the status came, moving the tree under a
                // click (hosted a14, runs 49561144254 and 49462888487: a double click on the first row missed it).
                Color.clear
            }
        }
        .frame(height: scale.length(Layout.branchButtonHeight))
        .dimmedWhenInactive(.branchButton)
    }

    private func button(_ line: SidebarBranchLine) -> some View {
        Button(action: toggle) {
            content(line, isSwitching: popup.flow.phase.showsProgress)
        }
        .buttonStyle(BranchButtonStyle(
            isOpen: popup.isPresented, isFocused: isFocused, isHovered: isHovered, override: plateOverride
        ))
        .focusable(interactions: .activate)
        .focused($isFocused)
        .focusEffectDisabled()
        .onKeyPress(keys: [.space, .return]) { _ in
            toggle()
            return .handled
        }
        .onHover(perform: hover)
        .background {
            WindowFrameProbe { popup.buttonFrameProvider = $0 }
            PointingHandCursorArea()
        }
        .help(Text(verbatim: tooltip(line)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: line.accessibilityLabel))
        .accessibilityHint(Text("git.branch.open.hint", tableName: "Git"))
        .accessibilityAddTraits(.isButton)
    }

    /// The line, measured against all of it (the first `BranchLineFit`) so the tooltip knows when something gave way.
    private func content(_ line: SidebarBranchLine, isSwitching: Bool) -> some View {
        BranchButtonContent(line: line, isSwitching: isSwitching)
            .readsTruncation(
                ideal: BranchButtonContent(line: line, isSwitching: isSwitching)
                    .environment(\.branchLineFitProbe, nil), // Only the line on screen tells the tests its fit.
                into: $isTruncated
            )
    }

    /// The whole line spelled out, only while the line on screen gives part of it up; the spoken form of what is
    /// shown in full adds nothing (UX1-15). Empty: no tooltip.
    private func tooltip(_ line: SidebarBranchLine) -> String {
        HoverTooltip.text(line.accessibilityLabel, addsInformation: false, isTruncated: isTruncated) ?? ""
    }

    private func hover(_ hovering: Bool) {
        withAnimation(Motion.branchButtonHover(isHovering: hovering, reduceMotion: reduceMotion)) {
            isHovered = hovering
        }
    }
}
