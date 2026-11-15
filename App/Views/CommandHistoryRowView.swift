import AppKit
import CoreKit
import SwiftUI

/// One Command History row (FR-TERM-21): the command on one line in the terminal font's family at the UI text size
/// (tail-truncated; the full text for VoiceOver, and in the tooltip while the line is cut or the command has several
/// lines, `ListRowTooltip`, UX1-15), then "exit N" in red with a failure mark (`SymbolName.commandFailed`, so the
/// selected row, white on the accent, still shows it by shape; UX2-09) when it failed, "×N" when it
/// ran more than once, and when it last ran ("2 min ago"), secondary. White on the selected row.
struct CommandHistoryRowView: View {
    let entry: CommandHistoryEntry
    let isSelected: Bool
    let fontName: String?
    let now: Date
    let calendar: Calendar
    @State private var isTruncated = false
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: scale.length(Layout.rowInnerSpacing)) {
            Text(verbatim: oneLine)
                .font(commandFont)
                .foregroundStyle(isSelected ? palette.onSelection : palette.label)
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(1)
                .readsTruncation(ideal: Text(verbatim: oneLine).font(commandFont), into: $isTruncated)
            Spacer(minLength: scale.length(Layout.spacingMedium))
            if let status = Self.failedStatus(of: entry) {
                HStack(spacing: scale.length(Layout.spacingXSmall)) {
                    Image(systemName: SymbolName.commandFailed)
                        .uiFont(Typography.popupRowDetail)
                        .accessibilityHidden(true)
                    detail(CommandHistoryText.exitStatus(status, bundle: bundle, locale: locale))
                }
                .foregroundStyle(isSelected ? palette.onSelection : palette.systemRed)
            }
            if entry.runCount > 1 {
                detail(CommandHistoryText.runCount(entry.runCount, bundle: bundle, locale: locale))
                    .foregroundStyle(isSelected ? palette.onSelection : palette.secondaryLabel)
            }
            detail(time)
                .foregroundStyle(isSelected ? palette.onSelection : palette.secondaryLabel)
        }
        .padding(.horizontal, scale.length(Layout.popupRowContentInset))
        .frame(height: scale.length(Layout.quickOpenRowHeight))
        .background {
            PopupSelectionPlate(isSelected: isSelected)
        }
        .contentShape(Rectangle())
        .help(Text(verbatim: ListRowTooltip.commandHistoryRow(
            command: entry.command, shown: oneLine, isTruncated: isTruncated
        ) ?? ""))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: CommandHistoryText.rowLabel(
            entry, time: time, bundle: bundle, locale: locale
        )))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    /// The exit status shown as a failure: any status but 0 (none while unknown).
    static func failedStatus(of entry: CommandHistoryEntry) -> Int32? {
        guard let status = entry.lastExitStatus, status != 0 else {
            return nil
        }
        return status
    }

    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    private var time: String {
        BranchRelativeDate.text(entry.lastRunAt, now: now, calendar: calendar, bundle: bundle, locale: locale)
    }

    /// A multi-line command shown on one line: its line breaks as spaces.
    private var oneLine: String {
        entry.command.split(whereSeparator: \.isNewline).joined(separator: " ")
    }

    /// The terminal font's family at the popup row's text size; the system monospaced font when it is not installed.
    private var commandFont: Font {
        let size = scale.textSize(Typography.popupRowTitle.size)
        if let fontName, NSFont(name: fontName, size: size) != nil {
            return .custom(fontName, fixedSize: size)
        }
        return .system(size: size, design: .monospaced)
    }

    private func detail(_ text: String) -> some View {
        Text(verbatim: text)
            .uiFont(Typography.popupRowDetail)
            .lineLimit(1)
            .fixedSize()
    }
}
