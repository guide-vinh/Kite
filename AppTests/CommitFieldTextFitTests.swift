import AppKit
@testable import Kite
import SwiftUI
import Testing

/// What the field's meta row gives up (brief 29B r3 fix 1): "Amending" before the id, the whole hint before any of it.
@MainActor
struct CommitFieldTextFitTests {
    private static let shortOID = "a1b2c3d"

    private func size(of view: some View, in width: CGFloat, _ text: UITextSize, locale: String = "en") -> CGSize {
        let root = view.environment(\.uiScale, text.scale).environment(\.locale, Locale(identifier: locale))
        return NSHostingController(rootView: root).sizeThatFits(in: CGSize(width: width, height: 1000))
    }

    private func lineHeight(_ text: UITextSize) -> CGFloat {
        let font = NSFont.systemFont(ofSize: text.scale.textSize(Typography.commitHint.size))
        return NSLayoutManager().defaultLineHeight(for: font)
    }

    @Test(arguments: [UITextSize.medium, .extraLarge])
    func theWordsGoBeforeTheId(text: UITextSize) {
        let label = CommitAmendingLabel(shortOID: Self.shortOID)
        let oid = Text(verbatim: Self.shortOID).uiFont(Typography.commitAmending).fixedSize()
        let oidWidth = size(of: oid, in: 1000, text).width
        let whole = size(of: label, in: 1000, text).width
        let narrow = size(of: label, in: whole - 1, text).width
        #expect(whole > oidWidth + 2 * text.scale.length(Layout.commitLineGap))
        #expect(narrow < whole - oidWidth / 2, "the words are gone")
        #expect(narrow > oidWidth, "the glyph and the whole id stay")
    }

    /// UX2-25: the hint is the field's one placeholder, in the summary's font; wrapped to its two lines it still fits
    /// above the meta row of the field at its minimum height.
    @Test(arguments: [UITextSize.medium, .extraLarge], ["en", "vi"])
    func thePlaceholderHintFitsTheEmptyField(text: UITextSize, locale: String) {
        let hint = CommitHintView(font: Typography.commitSummary)
        let oneLine = size(of: hint, in: 1000, text, locale: locale)
        let twoLines = size(of: hint, in: oneLine.width * 0.7, text, locale: locale)
        let scale = text.scale
        let room = scale.length(Layout.commitFieldMinHeight) - scale.length(Layout.commitMetaHeight)
            - scale.length(Layout.commitFieldTopPadding)
        #expect(twoLines.height > oneLine.height, "it wraps")
        #expect(twoLines.height <= room, "\(twoLines.height) in \(room)")
    }

    /// Review B-m8: where the hint would need three lines, the field shows the short placeholder on one line instead of
    /// nothing.
    @Test(arguments: [UITextSize.medium, .extraLarge], ["en", "vi"])
    func theFieldFallsBackToTheShortPlaceholder(text: UITextSize, locale: String) {
        let hint = CommitHintView(font: Typography.commitSummary, fallback: "git.commit.placeholder")
        let oneLine = size(of: hint, in: 1000, text, locale: locale)
        let tooNarrow = size(of: hint, in: oneLine.width * 0.2, text, locale: locale)
        let font = NSFont.systemFont(ofSize: text.scale.textSize(Typography.commitSummary.size))
        let line = NSLayoutManager().defaultLineHeight(for: font)
        #expect(tooNarrow.height > 0, "a placeholder still shows")
        #expect(tooNarrow.height < 1.5 * line, "on one line")
    }

    @Test(arguments: [UITextSize.medium, .extraLarge], ["en", "vi"])
    func theHintShowsWholeOrNotAtAll(text: UITextSize, locale: String) {
        let hint = CommitHintView()
        let line = lineHeight(text)
        let oneLine = size(of: hint, in: 1000, text, locale: locale)
        #expect(oneLine.height > 0)
        #expect(oneLine.height < 1.5 * line)
        let twoLines = size(of: hint, in: oneLine.width * 0.7, text, locale: locale)
        #expect(twoLines.height > 1.5 * line, "it wraps")
        #expect(twoLines.height < 2.5 * line)
        let tooNarrow = size(of: hint, in: oneLine.width * 0.2, text, locale: locale)
        #expect(tooNarrow.height == 0, "three lines would be needed: it drops")
    }
}
