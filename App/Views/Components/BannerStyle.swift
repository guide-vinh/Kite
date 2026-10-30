import SwiftUI

/// The look of a `BannerView`: glyph, tints, message font and shape. The presets are the app's banners; a re-skin
/// changes them
/// (and `Palette`) only.
struct BannerStyle {
    /// SF Symbol shown before the message.
    let systemImage: String
    let iconColor: Color
    /// Message color; `nil` keeps the primary label color.
    let textColor: Color?
    let background: Color
    /// Hairline color; `nil` draws no border.
    let border: Color?
    let shape: BannerShape
    /// Font of the glyph and message.
    let font: Font
}

extension BannerStyle {
    /// Error under the toolbar: red tint, bottom hairline, red warning glyph.
    static let error = BannerStyle(
        systemImage: SymbolName.error,
        iconColor: Palette.systemRed,
        textColor: nil,
        background: Palette.errorBannerBackground,
        border: Palette.errorBannerBorder,
        shape: .bar,
        font: Typography.callout
    )

    /// Calm yellow notice (terminal fallback environment).
    static let notice = BannerStyle(
        systemImage: SymbolName.notice,
        iconColor: Palette.secondaryLabel,
        textColor: nil,
        background: Palette.noticeBackground,
        border: nil,
        shape: .bar,
        font: Typography.callout
    )

    /// Merge or rebase in progress (`systemImage` is the operation's glyph), semibold as the Kite Sky design.
    static func gitOperation(systemImage: String) -> BannerStyle {
        BannerStyle(
            systemImage: systemImage,
            iconColor: Palette.gitOperationText,
            textColor: Palette.gitOperationText,
            background: Palette.gitOperationBannerBackground,
            border: Palette.gitOperationBannerBorder,
            shape: .inset,
            font: Typography.gitOperationBanner
        )
    }
}
