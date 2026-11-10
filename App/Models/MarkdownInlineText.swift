import Foundation
import SwiftUI

/// A Markdown block's inline text as an `AttributedString` (Foundation's parser with inline-only syntax): emphasis,
/// strong, strikethrough, code spans (in `codeFont`) and links (the preview handles their clicks). Raw HTML stays its
/// literal text. An inline image is never loaded: its alt text shows followed by "(image not loaded)" in
/// `secondaryColor`. Text that does not parse shows verbatim.
///
/// Two steps: `parsed(_:)` reads the Markdown (pure, run off the main actor with the block parse,
/// `MarkdownInlineTexts`); `styled(_:…)` only sets fonts and colors on its runs, so a view's `body` never parses.
enum MarkdownInlineText {
    static func attributed(
        _ source: String,
        codeFont: Font,
        secondaryColor: Color,
        bundle: Bundle = .main,
        locale: Locale = .current
    ) -> AttributedString {
        styled(parsed(source), codeFont: codeFont, secondaryColor: secondaryColor, bundle: bundle, locale: locale)
    }

    /// `source` parsed as inline Markdown, without fonts or colors; the verbatim text when it does not parse.
    static func parsed(_ source: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace,
            failurePolicy: .returnPartiallyParsedIfPossible
        )
        do {
            return try AttributedString(markdown: source, options: options)
        } catch {
            return AttributedString(source)
        }
    }

    /// `parsed` with code spans in `codeFont` and inline images replaced by their alt text and the "image not loaded"
    /// mark in `secondaryColor`.
    static func styled(
        _ parsed: AttributedString,
        codeFont: Font,
        secondaryColor: Color,
        bundle: Bundle = .main,
        locale: Locale = .current
    ) -> AttributedString {
        var text = parsed
        let codeRanges = text.runs.filter { $0.inlinePresentationIntent?.contains(.code) == true }.map(\.range)
        for range in codeRanges {
            text[range].font = codeFont
        }
        let imageRanges = text.runs.filter { $0.imageURL != nil }.map(\.range)
        for range in imageRanges.reversed() {
            let alt = String(text[range].characters)
            var replacement = AttributedString(imageNotLoaded(alt, bundle: bundle, locale: locale))
            replacement.foregroundColor = secondaryColor
            text.replaceSubrange(range, with: replacement)
        }
        return text
    }

    /// An image's description followed by the "image not loaded" mark ("diagram (image not loaded)").
    static func imageNotLoaded(_ description: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "preview.markdown.imageNotLoaded",
            defaultValue: "\(description) (image not loaded)",
            table: "Preview", bundle: bundle, locale: locale
        )
    }
}
