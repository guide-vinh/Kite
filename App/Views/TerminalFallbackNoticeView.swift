import SwiftUI

/// Non-blocking notice: the login-shell environment could not be captured, so the app's environment is used.
struct TerminalFallbackNoticeView: View {
    let onDismiss: () -> Void

    var body: some View {
        BannerView(
            style: .notice,
            message: Text("terminal.fallback.notice", tableName: "Terminal"),
            dismiss: LabeledAction(title: Text("terminal.fallback.dismiss", tableName: "Terminal")) {
                onDismiss()
            }
        )
    }
}
