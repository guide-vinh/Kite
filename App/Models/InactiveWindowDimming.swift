import SwiftUI

/// How much chrome dims while its window is not key (Floating Glass spec §7, §9): chrome glyphs at 0.5, the selected
/// tab or pill at 0.6 and the other tabs at 0.4, the breadcrumb at 0.8. Full opacity in the key window. Read from
/// SwiftUI's `controlActiveState` (`.key` and `.active` are the key window; `.inactive` is not). Pure
/// (`MicroDetailsTests`).
enum InactiveWindowDimming: Sendable, Equatable {
    /// An SF Symbol on the chrome (icon buttons, rail footer, navigator glyphs, the view-options button).
    case chromeGlyph
    /// An editor tab chip or terminal pill; the selected one stays brighter.
    case tab(isSelected: Bool)
    /// The editor's path bar.
    case breadcrumb
    /// The branch button (git spec §1).
    case branchButton

    /// The opacity in a window whose control state is `state`.
    func opacity(in state: ControlActiveState) -> Double {
        guard state == .inactive else {
            return Layout.fullOpacity
        }
        switch self {
        case .chromeGlyph: return Layout.inactiveChromeGlyphOpacity
        case let .tab(isSelected): return isSelected ? Layout.inactiveSelectedTabOpacity : Layout.inactiveTabOpacity
        case .breadcrumb: return Layout.inactiveBreadcrumbOpacity
        case .branchButton: return Layout.inactiveBranchButtonOpacity
        }
    }
}

/// Applies `InactiveWindowDimming` from the window's `controlActiveState`.
struct InactiveWindowDimmingModifier: ViewModifier {
    let dimming: InactiveWindowDimming
    @Environment(\.controlActiveState) private var controlActiveState

    func body(content: Content) -> some View {
        content.opacity(dimming.opacity(in: controlActiveState))
    }
}

extension View {
    /// Dims the view while its window is not key (`InactiveWindowDimming`).
    func dimmedWhenInactive(_ dimming: InactiveWindowDimming) -> some View {
        modifier(InactiveWindowDimmingModifier(dimming: dimming))
    }
}
