import SwiftUI

/// A centered loading state: a small spinner above a callout secondary label.
struct LoadingStateView: View {
    let label: Text
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: scale.length(Layout.spacingMedium)) {
            ProgressView()
                .controlSize(.small)
                .accessibilityHidden(true)
            label
                .font(Typography.callout)
                .foregroundStyle(palette.secondaryLabel)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, Layout.spacingXXLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}
