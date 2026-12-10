import SwiftUI

/// The Coordinator dashboard's leading edge (HUBV2): a strip in the shell's gutter that a drag moves (wider to the
/// left), clamped to the panel's bounds; the width is stored when the drag ends. VoiceOver adjusts it in
/// `Layout.hubDashboardResizeStep` steps. The column-resize pointer where the system has it (macOS 15).
struct HubDashboardResizeHandle: View {
    let dashboard: HubDashboardViewModel
    @State private var startWidth: CGFloat?
    @Environment(\.locale) private var locale

    var body: some View {
        Color.clear
            .frame(width: Layout.hubDashboardResizeHandleWidth)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .modifier(ColumnResizePointer())
            .gesture(drag)
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: HubDashboardText.resize(
                bundle: LocalizedBundle.bundle(for: locale), locale: locale
            )))
            .accessibilityAdjustableAction { direction in
                let step = direction == .increment ? Layout.hubDashboardResizeStep : -Layout.hubDashboardResizeStep
                dashboard.resize(to: dashboard.preferredWidth + step)
                dashboard.commitWidth()
            }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .global)
            .onChanged { value in
                let start = startWidth ?? dashboard.preferredWidth
                startWidth = start
                dashboard.resize(to: start - value.translation.width)
            }
            .onEnded { _ in
                startWidth = nil
                dashboard.commitWidth()
            }
    }
}
