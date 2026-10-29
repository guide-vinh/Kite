import SwiftUI

/// The window's error banner: a full-width red-tinted bar with the selectable message and a dismiss button, shown
/// while the picker or the open workspace has an error. Placed at the top of the content column.
struct ErrorBannerView: View {
    let viewModel: ProjectPickerViewModel

    var body: some View {
        if let message = viewModel.bannerMessage {
            BannerView(
                style: .error,
                message: Text(verbatim: message),
                isSelectable: true,
                dismiss: LabeledAction(title: Text("error.dismiss")) {
                    viewModel.dismissBanner()
                }
            )
        }
    }
}
