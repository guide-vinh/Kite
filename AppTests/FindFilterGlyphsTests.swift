@testable import Kite
import Testing

/// UX2-32: the regex toggle reads ".*", and the include and exclude fields carry different leading glyphs.
struct FindFilterGlyphsTests {
    @Test func regexIsDotStar() {
        #expect(FindOptionGlyph.regularExpression == .text(".*"))
        #expect(FindOptionGlyph.matchCase == .symbol(SymbolName.matchCase))
        #expect(FindOptionGlyph.wholeWord == .symbol(SymbolName.wholeWord))
    }

    /// UX2-33: no "Select a result" under an empty list; every other notice still shows.
    @Test func theSelectNoticeShowsOnlyWithResults() {
        #expect(FindPreviewNotice.noSelection.isShown(hasResults: true))
        #expect(!FindPreviewNotice.noSelection.isShown(hasResults: false))
        #expect(FindPreviewNotice.binary.isShown(hasResults: false))
        #expect(FindPreviewNotice.failed(.unreadable(path: "x")).isShown(hasResults: false))
    }

    @Test func includeAndExcludeAreToldApart() {
        #expect(SymbolName.findIncludeField != SymbolName.findExcludeField)
        #expect(SymbolName.findIncludeField == "plus.circle")
        #expect(SymbolName.findExcludeField == "minus.circle")
    }
}
