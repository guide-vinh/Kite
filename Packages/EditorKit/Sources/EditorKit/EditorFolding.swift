import AppKit

/// One editor's folding: changes the shown buffer's folds (`EditorBuffer.folds`) and lays the changed ranges out
/// again (`FoldingLayoutDelegate` hides them). Only the layout changes: never the text, the undo stack, the change
/// count or what Save writes.
///
/// Folds never hide the caret or a selection: `reveal(_:)` (every selection change, every caret, a find result,
/// Go to Line, a scroll to a range) unfolds the folds an end of a range would be hidden in, and
/// `unfold(touching:)` (before every edit the text view makes) unfolds the folds the edit is inside or touches.
@MainActor
final class EditorFolding {
    let layoutDelegate = FoldingLayoutDelegate()
    weak var buffer: EditorBuffer?
    private weak var layoutManager: NSLayoutManager?
    /// Called after the folds changed (the text view and the gutter redraw).
    var onChange: (() -> Void)?
    /// The last regions found, for the buffer, text revision, language and tab width they were found for.
    private var cache: (key: RegionKey, regions: [FoldRegion], lines: Set<Int>)?
    /// The regions being found off the main thread for the gutter (`displayedRegionLines`).
    private var finding: RegionKey?

    private struct RegionKey: Equatable {
        let buffer: ObjectIdentifier
        let revision: Int
        let language: SyntaxLanguage
        let tabWidth: Int
    }

    init(layoutManager: NSLayoutManager) {
        self.layoutManager = layoutManager
        layoutManager.delegate = layoutDelegate
        layoutDelegate.folds = { [weak self] in
            self?.folds ?? FoldSet()
        }
    }

    /// The shown buffer's folds.
    var folds: FoldSet {
        buffer?.folds ?? FoldSet()
    }

    /// The buffer's fold regions (`FoldRegionFinder`), found again only after the text or the settings changed.
    func regions(language: SyntaxLanguage, tabWidth: Int) -> [FoldRegion] {
        cachedRegions(language: language, tabWidth: tabWidth).regions
    }

    /// The header lines for the gutter's markers, without waiting: those of the current regions once found, else
    /// those last found for this buffer (an older text) while the current ones are found off the main thread (then
    /// the gutter redraws). Typing with the pointer over the gutter so never waits for a whole-document scan.
    func displayedRegionLines(language: SyntaxLanguage, tabWidth: Int) -> Set<Int> {
        guard let buffer else {
            return []
        }
        let key = regionKey(buffer, language: language, tabWidth: tabWidth)
        if let cache, cache.key == key {
            return cache.lines
        }
        if finding != key {
            finding = key
            find(key, text: NSString(string: buffer.storage.mutableString) as String, lineIndex: buffer.lineIndex)
        }
        return cache?.key.buffer == key.buffer ? cache?.lines ?? [] : []
    }

    private func find(_ key: RegionKey, text: String, lineIndex: LineIndex) {
        Task { [weak self] in
            let regions = await Task.detached(priority: .userInitiated) {
                FoldRegionFinder.regions(
                    in: text as NSString,
                    lineIndex: lineIndex,
                    language: key.language,
                    tabWidth: key.tabWidth
                )
            }.value
            self?.found(regions, for: key)
        }
    }

    private func found(_ regions: [FoldRegion], for key: RegionKey) {
        if finding == key {
            finding = nil
        }
        guard let buffer, regionKey(buffer, language: key.language, tabWidth: key.tabWidth) == key else {
            return // The text changed meanwhile: the next request finds the regions again.
        }
        cache = (key, regions, Set(regions.map(\.line)))
        onChange?()
    }

    private func regionKey(_ buffer: EditorBuffer, language: SyntaxLanguage, tabWidth: Int) -> RegionKey {
        RegionKey(
            buffer: ObjectIdentifier(buffer),
            revision: buffer.textRevision,
            language: language,
            tabWidth: tabWidth
        )
    }

    private func cachedRegions(language: SyntaxLanguage, tabWidth: Int) -> (regions: [FoldRegion], lines: Set<Int>) {
        guard let buffer else {
            return ([], [])
        }
        let key = regionKey(buffer, language: language, tabWidth: tabWidth)
        if let cache, cache.key == key {
            return (cache.regions, cache.lines)
        }
        let regions = FoldRegionFinder.regions(
            in: buffer.storage.mutableString,
            lineIndex: buffer.lineIndex,
            language: language,
            tabWidth: tabWidth
        )
        let lines = Set(regions.map(\.line))
        cache = (key, regions, lines)
        return (regions, lines)
    }

    func fold(_ ranges: [Range<Int>]) {
        let new = ranges.filter { !folds.contains($0) }
        guard !new.isEmpty else {
            return
        }
        buffer?.folds.insert(new)
        relayout(new)
    }

    func unfold(_ ranges: [Range<Int>]) {
        let existing = ranges.filter { folds.contains($0) }
        guard !existing.isEmpty else {
            return
        }
        buffer?.folds.remove(existing)
        relayout(existing)
    }

    func unfoldAll() {
        unfold(folds.folds)
    }

    /// Unfolds every fold an end of one of `ranges` (selections or carets) would be hidden in.
    func reveal(_ ranges: [NSRange]) {
        let folds = folds
        guard !folds.isEmpty else {
            return
        }
        unfold(ranges.flatMap { folds.folds(around: $0.location) + folds.folds(around: NSMaxRange($0)) })
    }

    /// Unfolds every fold an edit of `ranges` (the text before the edit) is inside or touches.
    func unfold(touching ranges: [NSRange]) {
        let folds = folds
        guard !folds.isEmpty else {
            return
        }
        unfold(ranges.flatMap { folds.folds(touching: $0.location ..< NSMaxRange($0)) })
    }

    /// Lays out again the ranges of folds an edit dropped without the editor unfolding them first (an edit made
    /// on the storage directly); called before drawing.
    func relayoutDroppedFolds() {
        guard let buffer, !buffer.droppedFoldRanges.isEmpty else {
            return
        }
        let ranges = buffer.droppedFoldRanges
        buffer.droppedFoldRanges = []
        relayout(ranges)
    }

    private func relayout(_ ranges: [Range<Int>]) {
        guard let layoutManager, let length = layoutManager.textStorage?.length else {
            return
        }
        for range in ranges {
            let lower = min(range.lowerBound, length)
            let characters = NSRange(location: lower, length: min(range.upperBound, length) - lower)
            layoutManager.invalidateGlyphs(forCharacterRange: characters, changeInLength: 0, actualCharacterRange: nil)
            layoutManager.invalidateLayout(forCharacterRange: characters, actualCharacterRange: nil)
        }
        onChange?()
    }
}
