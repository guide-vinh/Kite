import SwiftUI

/// A task group's header in the Run segment (step 47): "Make", "Scripts" or "Swift" in the uppercase section header
/// look (`SectionHeaderView`), under the Tasks header.
struct RunGroupHeaderView: View {
    let group: RunTaskGroup
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        let title = RunText.group(group, bundle: LocalizedBundle.bundle(for: locale), locale: locale)
        SectionHeaderView(title: Text(verbatim: title))
            .padding(.leading, scale.length(Layout.runHeaderLeadingPadding))
            .padding(.trailing, scale.length(Layout.runHeaderTrailingPadding))
            .frame(minHeight: scale.length(Layout.runSectionHeaderHeight))
    }
}
