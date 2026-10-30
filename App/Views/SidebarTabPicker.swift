import AppKit
import SwiftUI

/// The sidebar's Files / Changes / Search segmented control: spans the sidebar's width inside the 6/12/8/12 padding.
/// Search is a fixed-width magnifying-glass segment (its title is the tooltip and VoiceOver label); Files and Changes
/// share the rest in proportion to their labels (`.fillProportionally`), so "Changes (n)" still fits at the narrowest
/// sidebar (equal thirds or halves of the rest would truncate it). An `NSSegmentedControl`: SwiftUI's segmented
/// `Picker` keeps its intrinsic width on macOS and does not stretch.
struct SidebarTabPicker: View {
    @Binding var selection: SidebarTab
    let filesTitle: String
    let changesTitle: String
    var searchTitle = String(localized: "search.tab", table: "Search")

    var body: some View {
        EqualSegmentedControl(
            labels: [filesTitle, changesTitle],
            symbols: [EqualSegmentedControl.SymbolSegment(
                symbolName: SymbolName.search, title: searchTitle, width: Layout.sidebarSearchSegmentWidth
            )],
            distribution: .fillProportionally,
            accessibilityLabel: String(localized: "sidebar.tab.label", table: "Workspace"),
            selectedIndex: Binding(
                get: { SidebarTab.allCases.firstIndex(of: selection) ?? 0 },
                set: { index in
                    if SidebarTab.allCases.indices.contains(index) {
                        selection = SidebarTab.allCases[index]
                    }
                }
            )
        )
        .frame(maxWidth: .infinity)
        .padding(Layout.sidebarSegmentedInsets)
    }
}
