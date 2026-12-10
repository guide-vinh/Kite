import CoreKit
import SwiftUI

/// One problem of the last run (step 47, FR-RUN-08): the severity glyph (semantic colours), the file name and
/// `line:col`, then the message on one line, cut at its end. The help has the full message and the path (relative to
/// the project); an unresolved row is dimmed and its help says why it does not open. Its accessibility press (AXPress,
/// VoiceOver's VO-Space) does what a click does: `open` (POL2).
struct RunProblemRowView: View {
    let row: RunProblemRow
    /// What a click on the row does (`RunPanelViewModel.open`); also the row's accessibility press.
    let open: @MainActor () -> Void
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.sidebarTypography) private var typography
    @Environment(\.backgroundProminence) private var backgroundProminence
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.rowInnerSpacing)) {
            Image(systemName: glyph)
                .uiFont(Typography.runRowGlyph)
                .foregroundStyle(isSelected ? palette.onSelection : tint)
                .frame(width: scale.length(Layout.runRowGlyphColumn))
            Text(verbatim: "\(row.fileName):\(row.position)")
                .font(typography.body)
                .foregroundStyle(text(palette.label))
                .lineLimit(1)
                .layoutPriority(1)
            Text(verbatim: row.problem.message)
                .font(typography.secondary)
                .foregroundStyle(text(palette.secondaryLabel))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: typography.changeRowHeight)
        .contentShape(Rectangle())
        .help(Text(verbatim: RunText.help(of: row, bundle: bundle, locale: locale)))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: accessibilityLabel))
        .accessibilityAction(.default) { open() }
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private var isSelected: Bool {
        backgroundProminence == .increased
    }

    /// A row's text colour: white on the focused selection, dimmed for a row that does not open.
    private func text(_ color: Color) -> Color {
        if isSelected {
            return palette.onSelection
        }
        return row.isOpenable ? color : palette.disabledLabel
    }

    private var glyph: String {
        switch row.problem.severity {
        case .error: SymbolName.problemError
        case .warning: SymbolName.problemWarning
        case .note: SymbolName.problemNote
        }
    }

    private var tint: Color {
        switch row.problem.severity {
        case .error: palette.systemRed
        case .warning: palette.systemOrange
        case .note: palette.secondaryLabel
        }
    }

    /// "Error, Main.swift 12:5, cannot find 'x' in scope" (and why it does not open).
    private var accessibilityLabel: String {
        let severity = RunText.severity(row.problem.severity, bundle: bundle, locale: locale)
        let place = "\(row.fileName) \(row.position)"
        guard case let .unresolved(reason) = row.location else {
            return [severity, place, row.problem.message].joined(separator: ", ")
        }
        return [severity, place, row.problem.message, RunText.unresolved(reason, bundle: bundle, locale: locale)]
            .joined(separator: ", ")
    }
}
