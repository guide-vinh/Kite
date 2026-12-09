import SwiftUI

/// Reports a control's frame to `CommitControlProbe`; nothing in the app, where there is no probe.
struct CommitControlProbeModifier: ViewModifier {
    let control: CommitControlProbe.Control
    @Environment(\.commitControlProbe) private var probe

    func body(content: Content) -> some View {
        content.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
            probe?.placed(control, frame: frame)
        }
    }
}

extension View {
    func commitControlProbe(_ control: CommitControlProbe.Control) -> some View {
        modifier(CommitControlProbeModifier(control: control))
    }
}
