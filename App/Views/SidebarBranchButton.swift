import AppKit
import SwiftUI

/// The branch under the project name, the one way to the branch popup (git spec §1): 22 pt, `BranchButtonContent` on
/// the plate of `BranchButtonPlateState`. Space or ↩ opens it with keyboard focus. Not a repository: the same line, but
/// no button. While the status is unknown (`nil`) it keeps its height, empty, so the navigator does not move when it
/// arrives. One accessibility element; the full text is also the tooltip. Dims to 0.6 in an inactive window.
struct SidebarBranchButton: View {
    let line: SidebarBranchLine?
    let popup: BranchPopupViewModel
    /// Opens or closes the popup under the rule of every card (`WorkspaceViewModel.toggleBranches`).
    let toggle: @MainActor () -> Void
    @FocusState private var isFocused: Bool
    @State private var isHovered = false
    @Environment(\.branchButtonPlateOverride) private var plateOverride
    @Environment(\.uiScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if let line, line.isInteractive {
                button(line)
            } else if let line {
                BranchButtonContent(line: line, isSwitching: false)
                    .help(Text(verbatim: line.accessibilityLabel))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: line.accessibilityLabel))
            }
        }
        .frame(height: scale.length(Layout.branchButtonHeight))
        .dimmedWhenInactive(.branchButton)
    }

    private func button(_ line: SidebarBranchLine) -> some View {
        Button(action: toggle) {
            BranchButtonContent(line: line, isSwitching: popup.flow.phase.showsProgress)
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
        }
        .help(Text(verbatim: line.accessibilityLabel))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: line.accessibilityLabel))
        .accessibilityHint(Text("git.branch.open.hint", tableName: "Git"))
        .accessibilityAddTraits(.isButton)
    }

    private func hover(_ hovering: Bool) {
        withAnimation(Motion.branchButtonHover(isHovering: hovering, reduceMotion: reduceMotion)) {
            isHovered = hovering
        }
        if hovering {
            NSCursor.pointingHand.push()
        } else {
            NSCursor.pop()
        }
    }
}
