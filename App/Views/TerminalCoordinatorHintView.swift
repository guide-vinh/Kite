import SwiftUI

/// The hub window's one-time hint over the coordinator's terminal (HUBINTRO), with the fallback notice's look: an
/// example of what to tell the coordinator. × hides it for good (`dismissCoordinatorHint()`).
struct TerminalCoordinatorHintView: View {
    let onDismiss: () -> Void
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        BannerView(
            style: .notice(palette),
            message: Text("terminal.coordinatorHint", tableName: "Terminal", bundle: bundle),
            dismiss: LabeledAction(
                title: Text("terminal.coordinatorHint.dismiss", tableName: "Terminal", bundle: bundle)
            ) {
                onDismiss()
            }
        )
    }
}
