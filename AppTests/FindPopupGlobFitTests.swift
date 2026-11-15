import AppKit
@testable import Kite
import Testing

/// The Find in Files popup's glob fields at the minimum window (brief 30 G5): both show `*Tests.swift` whole at every
/// text size, in English and Vietnamese, and the disclosure gives up its label before a field gets narrower than that.
@MainActor
@Suite(.serialized)
struct FindPopupGlobFitTests {
    private static let sample = "*Tests.swift"

    /// The window width whose card puts the label before the fields (the minimum window before UX2-01).
    private static let narrowWindowWidth: ScalableLength = 640

    private func minimumWindow(at scale: UIScale) -> NSSize {
        NSSize(width: scale.length(Layout.windowMinWidth), height: scale.length(Layout.windowMinHeight))
    }

    @Test(arguments: UITextSize.allCases, ["en", "vi"])
    func bothGlobsAreWholeAtTheMinimumWindow(size: UITextSize, locale: String) async throws {
        let scale = size.scale
        let hosted = try await FindPopupFieldWindow.make(
            scale: scale, size: minimumWindow(at: scale), locale: Locale(identifier: locale)
        )
        defer { hosted.window.close() }
        hosted.window.layoutIfNeeded()
        let globs = hosted.fields.suffix(2)
        try #require(globs.count == 2)
        for field in globs {
            let text = (Self.sample as NSString).size(withAttributes: [.font: field.font as Any]).width
            #expect(field.frame.width >= text, "\(size) \(locale): \(field.frame.width) for \(text)")
        }
    }

    @Test(arguments: UITextSize.allCases)
    func labelGoesBeforeAFieldGetsNarrow(size: UITextSize) {
        let scale = size.scale
        let label: CGFloat = 200
        // A typical status ("Matches: 12 · Files: 3"), measured at Medium; the fields keep their width beside it. The
        // narrow card is the one the 640 pt minimum window gave (UX2-01 raised the minimum to 720 pt).
        let narrowCard = FindPopupFilterRow(
            cardWidth: scale.length(Self.narrowWindowWidth) - 2 * Layout.findPopupWindowMargin, scale: scale,
            labelWidth: label, statusWidth: 110
        )
        #expect(!narrowCard.fieldsKeepTheirWidth, "\(size)")
        #expect(narrowCard.fieldWidth(withLabel: false) >= scale.length(Layout.findPopupGlobMinWidth), "\(size)")
        let typicalCard = FindPopupFilterRow(
            cardWidth: scale.length(Layout.findPopupWidth), scale: scale, labelWidth: label, statusWidth: 150
        )
        #expect(typicalCard.fieldsKeepTheirWidth, "\(size)")
    }

    /// The minimum field width holds `*Tests.swift` plus the field's padding at every size.
    @Test(arguments: UITextSize.allCases)
    func minimumFieldWidthHoldsTheSample(size: UITextSize) {
        let scale = size.scale
        let font = NSFont.systemFont(ofSize: scale.textSize(Typography.body.size))
        let text = (Self.sample as NSString).size(withAttributes: [.font: font]).width
        let padding = 2 * scale.length(Layout.findPopupFieldHorizontalPadding)
        #expect(scale.length(Layout.findPopupGlobMinWidth) >= ceil(text) + padding, "\(size)")
    }
}
