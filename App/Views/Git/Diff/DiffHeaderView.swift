import EditorKit
import SwiftUI

/// A diff tab's header in place of the path bar (git spec §7): the path, stats and note on the left, the view toggle
/// and
/// the chip on the right. In a narrow panel the folders go first, then the chip keeps only its glyph, then the name
/// truncates.
struct DiffHeaderView: View {
    let viewModel: WorkspaceViewModel
    let tab: EditorTab
    let diff: DiffTabViewModel

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(showsFolders: true, chipShowsTitle: true)
            row(showsFolders: false, chipShowsTitle: true)
            row(showsFolders: false, chipShowsTitle: false)
            row(showsFolders: false, chipShowsTitle: false, isNameFixed: false)
        }
        .padding(.horizontal, scale.length(Layout.breadcrumbHorizontalInset))
        .frame(height: scale.length(Layout.diffHeaderHeight))
        .background(alignment: .bottom) {
            palette.separator.frame(height: Layout.hairlineWidth)
        }
    }

    private func row(showsFolders: Bool, chipShowsTitle: Bool, isNameFixed: Bool = true) -> some View {
        HStack(spacing: scale.length(Layout.diffHeaderGap)) {
            DiffPathView(
                segments: Breadcrumb.segments(
                    for: tab.url, projectRoot: viewModel.project.url, projectName: viewModel.projectName
                ),
                renamedFrom: diff.content.renamedFrom,
                showsFolders: showsFolders,
                isFixed: isNameFixed
            )
            if let stats = diff.content.stats {
                DiffStatsView(stats: stats)
            }
            ForEach(diff.content.notes, id: \.self) { note in
                DiffNotePill(note: note)
            }
            Spacer(minLength: 0)
            if diff.content.document != nil {
                DiffStyleToggle(style: Bindable(viewModel.editorTabs).diffViewStyle)
            }
            if let chip = diff.chip {
                DiffChipButton(action: chip, showsTitle: chipShowsTitle, detail: detail, perform: diff.performChip)
            }
        }
    }

    /// In the view's language (review B-m10).
    private var detail: String? {
        diff.conflictsBeforeMarking.map {
            DiffChipText.markResolvedBlocked($0, bundle: LocalizedBundle.bundle(for: locale), locale: locale)
        }
    }
}
