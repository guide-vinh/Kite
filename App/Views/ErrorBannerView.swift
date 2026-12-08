import SwiftUI

/// A window's error banner: a full-width red-tinted bar with the selectable message and a dismiss button, shown while
/// `message` is set. The Welcome window shows the picker's open failure, a project window its workspace's error.
/// Placed at the top of the content column. With `retry`, a Retry button sits before the dismiss button (a watcher
/// that could not start, FR-TREE-10).
struct ErrorBannerView: View {
    let message: String?
    /// The message is only something to know: the calm notice look.
    var isNotice = false
    var retry: LabeledAction?
    let dismiss: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        if let message {
            BannerView(
                style: isNotice ? .notice(palette) : .error(palette),
                message: Text(verbatim: message),
                isSelectable: true,
                action: retry,
                dismiss: LabeledAction(title: Text("error.dismiss")) {
                    dismiss()
                }
            )
        }
    }
}
