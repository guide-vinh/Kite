import CoreKit
import SwiftUI

/// One task of the Run segment (step 47, FR-RUN-05): the group's glyph, the task's name (primary) and its description
/// or command line (secondary, cut at its end), and the Run button at the trailing end while the pointer is over the
/// row or the row is the focused selection. The full command line is the row's help. Its accessibility press (AXPress,
/// VoiceOver's VO-Space) does what a click does, `select`; Run stays a named action (POL2).
struct RunTaskRowView: View {
    let task: ProjectTask
    /// The row is selected in the focused list: the Run button shows without a pointer.
    let showsButton: Bool
    let canRun: Bool
    /// What a click on the row does: selects it (the list's selection); also the row's accessibility press.
    let select: @MainActor () -> Void
    let run: @MainActor () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.sidebarTypography) private var typography
    @Environment(\.backgroundProminence) private var backgroundProminence
    @Environment(\.locale) private var locale
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: scale.length(Layout.rowInnerSpacing)) {
            glyphView
            Text(verbatim: task.name)
                .font(typography.body)
                .foregroundStyle(isSelected ? palette.onSelection : palette.label)
                .lineLimit(1)
                .layoutPriority(1)
            Text(verbatim: task.detail ?? task.commandLine)
                .font(typography.secondary)
                .foregroundStyle(isSelected ? palette.onSelection : palette.secondaryLabel)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            if isHovered || showsButton {
                Button(action: run) {
                    Image(systemName: SymbolName.runTask)
                }
                .buttonStyle(RunRowButtonStyle())
                .disabled(!canRun)
                .help(Text(verbatim: RunText.runHelp(task, bundle: bundle, locale: locale)))
                .accessibilityLabel(Text(verbatim: RunText.runHelp(task, bundle: bundle, locale: locale)))
            }
        }
        .frame(minHeight: typography.changeRowHeight)
        .contentShape(Rectangle())
        .rechecksHover($isHovered)
        .onHover { isHovered = $0 }
        .help(Text(verbatim: task.commandLine))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: task.name))
        .accessibilityValue(Text(verbatim: task.detail ?? task.commandLine))
        .accessibilityAction(.default) { select() }
        .accessibilityActions {
            Button(RunText.runHelp(task, bundle: bundle, locale: locale), action: run)
        }
    }

    /// The group's glyph, fitted into the column: at the row's point size the hammer is wider than the column and
    /// reached about 3 pt further left than the box and the Swift glyphs (POL1, ADR 2026-11-24).
    private var glyphView: some View {
        Image(systemName: glyph)
            .resizable()
            .scaledToFit()
            .uiFont(Typography.runRowGlyph)
            .foregroundStyle(isSelected ? palette.onSelection : palette.secondaryLabel)
            .frame(width: scale.length(Layout.runRowGlyphColumn), height: scale.length(Layout.runRowGlyphPointSize))
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private var isSelected: Bool {
        backgroundProminence == .increased
    }

    private var glyph: String {
        switch RunTaskGroup(kind: task.kind) {
        case .make: SymbolName.runTaskMake
        case .scripts: SymbolName.runTaskScript
        case .swift: SymbolName.runTaskSwift
        }
    }
}
