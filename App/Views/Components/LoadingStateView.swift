import SwiftUI

/// A centered loading state: a small spinner above a callout secondary label.
struct LoadingStateView: View {
    let label: Text

    var body: some View {
        VStack(spacing: Layout.spacingMedium) {
            ProgressView()
                .controlSize(.small)
                .accessibilityHidden(true)
            label
                .font(Typography.callout)
                .foregroundStyle(Palette.secondaryLabel)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, Layout.spacingXXLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}
