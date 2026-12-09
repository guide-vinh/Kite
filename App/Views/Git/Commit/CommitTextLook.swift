import AppKit

/// How the commit message is set at a UI text size in a theme (git spec §6): summary 13, body 12 after the first blank
/// line, both `Label`; past 72 characters a dotted `CommitLengthOver` underline under the characters past 72 (UX2-26).
@MainActor
struct CommitTextLook: Equatable {
    let scale: UIScale
    let theme: ThemeID

    var textColor: NSColor {
        KiteTheme.nsColor(.label, theme: theme)
    }

    var inset: NSSize {
        NSSize(width: 0, height: scale.length(Layout.commitFieldTopPadding))
    }

    func apply(to textView: NSTextView, metrics: CommitMessageMetrics) {
        guard let storage = textView.textStorage else { return }
        let summaryFont = NSFont.systemFont(ofSize: scale.textSize(Typography.commitSummary.size))
        let bodyFont = NSFont.systemFont(ofSize: scale.textSize(Typography.commitBody.size))
        textView.typingAttributes = [
            .font: metrics.bodyStart == nil ? summaryFont : bodyFont,
            .foregroundColor: textColor,
        ]
        let whole = NSRange(location: 0, length: storage.length)
        storage.beginEditing()
        storage.setAttributes([.font: summaryFont, .foregroundColor: textColor], range: whole)
        if let start = metrics.bodyStart, start < storage.length {
            storage.addAttribute(
                .font, value: bodyFont, range: NSRange(location: start, length: storage.length - start)
            )
        }
        if let overflow = metrics.overflowRange {
            storage.addAttributes([
                .underlineStyle: NSUnderlineStyle.patternDot.union(.single).rawValue,
                .underlineColor: KiteTheme.nsColor(.commitLengthOver, theme: theme),
            ], range: overflow)
        }
        storage.endEditing()
    }
}
