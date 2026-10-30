import SwiftUI

/// A window's error banner: a full-width red-tinted bar with the selectable message and a dismiss button, shown while
/// `message` is set. The Welcome window shows the picker's open failure, a project window its workspace's error.
/// Placed at the top of the content column.
struct ErrorBannerView: View {
    let message: String?
    let dismiss: () -> Void

    var body: some View {
        if let message {
            BannerView(
                style: .error,
                message: Text(verbatim: message),
                isSelectable: true,
                dismiss: LabeledAction(title: Text("error.dismiss")) {
                    dismiss()
                }
            )
        }
    }
}
