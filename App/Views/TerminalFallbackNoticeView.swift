import SwiftUI

/// Non-blocking notice: the login-shell environment could not be captured, so the app's environment is used.
struct TerminalFallbackNoticeView: View {
    let onDismiss: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        BannerView(
            style: .notice(palette),
            message: Text("terminal.fallback.notice", tableName: "Terminal"),
            dismiss: LabeledAction(title: Text("terminal.fallback.dismiss", tableName: "Terminal")) {
                onDismiss()
            }
        )
    }
}
