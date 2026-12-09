import AppKit
import CoreKit
import EditorKit
import SwiftUI

/// The diff view's configuration from the theme, the text size and Settings. Code colours are the editor's
/// (`EditorPaletteMapping`), so the diff follows the theme in the same way.
@MainActor
enum DiffConfigurationMapping {
    static func configuration(
        theme: ThemeID,
        colorScheme: ColorScheme,
        scale: UIScale,
        appearance: AppearanceSettingsViewModel,
        tabWidth: Int
    ) -> DiffViewConfiguration {
        let fontSize = appearance.editorFontSize
        return DiffViewConfiguration(
            fontName: appearance.terminalFontName,
            fontSize: fontSize,
            tabWidth: tabWidth,
            metrics: metrics(scale: scale, fontSize: fontSize),
            syntax: EditorPaletteMapping.palette(theme: theme, colorScheme: colorScheme),
            colors: palette(theme: theme, colorScheme: colorScheme)
        )
    }

    static func metrics(scale: UIScale, fontSize: Double) -> DiffMetrics {
        let fontRow = (fontSize * Layout.diffRowFontFactor + Layout.diffRowFontPadding).rounded(.up)
        return DiffMetrics(
            rowHeight: max(Double(scale.length(Layout.diffRowHeight)), fontRow),
            hunkRowHeight: max(Double(scale.length(Layout.diffHunkRowHeight)), fontRow),
            barWidth: Double(scale.length(Layout.diffBarWidth)),
            numberColumnWidth: Double(scale.length(Layout.diffNumberColumnWidth)),
            numberTrailingInset: Double(scale.length(Layout.diffNumberTrailingInset)),
            signColumnWidth: Double(scale.length(Layout.diffSignColumnWidth)),
            emphasisRadius: Double(scale.length(Layout.diffEmphasisRadius)),
            trailingInset: Double(scale.length(Layout.diffTrailingInset)),
            numberFontSize: Double(scale.length(Layout.diffNumberFontSize)),
            hunkFontSize: Double(scale.length(Layout.diffHunkFontSize))
        )
    }

    private static func palette(theme: ThemeID, colorScheme: ColorScheme) -> DiffPalette {
        let name: NSAppearance.Name = colorScheme == .dark ? .darkAqua : .aqua
        let appearance = NSAppearance(named: name) ?? NSAppearance.currentDrawing()
        var result: DiffPalette?
        appearance.performAsCurrentDrawingAppearance {
            result = makePalette(theme: theme)
        }
        // `performAsCurrentDrawingAppearance` runs its block synchronously, so `result` is always set here.
        return result ?? makePalette(theme: theme)
    }

    private static func makePalette(theme: ThemeID) -> DiffPalette {
        let color = { (name: ColorAssetName) in KiteTheme.terminalColor(name, theme: theme) }
        return DiffPalette(
            addedBackground: color(.diffAddedBackground),
            removedBackground: color(.diffRemovedBackground),
            addedEmphasis: color(.diffAddedEmphasis),
            removedEmphasis: color(.diffRemovedEmphasis),
            addedText: color(.diffAddedText),
            removedText: color(.diffRemovedText),
            gutterAdded: color(.diffGutterAdded),
            gutterRemoved: color(.diffGutterRemoved),
            hunkBackground: color(.diffHunkBackground),
            hunkText: color(.diffHunkText),
            filler: color(.tabStripBackground),
            separator: color(.separator),
            conflict: DiffConflictColors(
                markerBackground: color(.diffConflictMarkerBackground),
                oursBackground: color(.diffConflictOursBackground),
                theirsBackground: color(.diffConflictTheirsBackground),
                markerBar: color(.diffGutterConflictMarker),
                oursBar: color(.diffGutterOurs),
                theirsBar: color(.diffGutterTheirs)
            )
        )
    }
}
