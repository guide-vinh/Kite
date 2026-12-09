import AppKit

/// The installed monospaced font families, read from `NSFontManager`: every visible family whose regular face is
/// fixed-pitch.
struct FontManagerMonospacedFontLister: MonospacedFontListing {
    /// Size used only to instantiate a face for the fixed-pitch check (any size gives the same answer).
    private static let probeSize: CGFloat = 12
    /// `NSFontManager`'s weight of a regular face (its scale is 0–15, 5 = regular).
    private static let regularWeight = 5
    /// Families whose names start with this are private system fonts, not meant to be picked.
    private static let hiddenFamilyPrefix = "."

    func monospacedFamilies() -> [TerminalFontFamily] {
        let manager = NSFontManager.shared
        let families = manager.availableFontFamilies.filter { !$0.hasPrefix(Self.hiddenFamilyPrefix) }
        return families.compactMap { family in
            guard let font = manager.font(
                withFamily: family, traits: [], weight: Self.regularWeight, size: Self.probeSize
            ), font.isFixedPitch else {
                return nil
            }
            return TerminalFontFamily(familyName: family, fontName: font.fontName)
        }
        .sorted { $0.familyName.localizedStandardCompare($1.familyName) == .orderedAscending }
    }
}
