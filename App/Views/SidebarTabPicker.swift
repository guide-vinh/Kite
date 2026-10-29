import AppKit
import SwiftUI

/// The sidebar's Files / Changes segmented control: spans the sidebar's width inside the 6/12/8/12 padding, with
/// equal segments. An `NSSegmentedControl` with `.fillEqually`: SwiftUI's segmented `Picker` keeps its intrinsic
/// width on macOS and does not stretch.
struct SidebarTabPicker: View {
    @Binding var selection: SidebarTab
    let filesTitle: String
    let changesTitle: String

    var body: some View {
        EqualSegmentedControl(
            labels: [filesTitle, changesTitle],
            accessibilityLabel: String(localized: "sidebar.tab.label", table: "Workspace"),
            selectedIndex: Binding(
                get: { selection == .files ? 0 : 1 },
                set: { selection = $0 == 0 ? .files : .changes }
            )
        )
        .frame(maxWidth: .infinity)
        .padding(Layout.sidebarSegmentedInsets)
    }
}
