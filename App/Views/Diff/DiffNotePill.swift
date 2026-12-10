import SwiftUI

/// A note in a diff's header: `SunText` on `SunFill` (spec §7).
struct DiffNotePill: View {
    let note: DiffNote

    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        title
            .uiFont(Typography.diffNote)
            .foregroundStyle(palette.asset(.sunText))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, scale.length(Layout.diffNotePadding))
            .frame(height: scale.length(Layout.diffNoteHeight))
            .background(palette.sunFill, in: RoundedRectangle(cornerRadius: Layout.Radius.badge, style: .continuous))
    }

    private var title: Text {
        switch note {
        case .binary: Text("git.diff.note.binary", tableName: "Git")
        case .conflict: Text("git.diff.note.conflict", tableName: "Git")
        case let .renamed(similarity): Text("git.diff.note.renamed \(similarity)", tableName: "Git")
        case let .mode(old, new): Text("git.diff.note.mode \(old) \(new)", tableName: "Git")
        case .deleted: Text("git.diff.note.deleted", tableName: "Git")
        case .untracked: Text("git.diff.note.untracked", tableName: "Git")
        case let .size(bytes): Text(verbatim: DiffText.size(bytes, locale: locale))
        }
    }
}
