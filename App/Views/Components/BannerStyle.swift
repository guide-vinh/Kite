import SwiftUI

/// The look of a `BannerView`: glyph, tints, message font and shape. The presets are the app's banners, in the colours
/// of the window's theme (`palette`); a re-skin changes them (and `Palette`) only.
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
    let font: FontToken
}

extension BannerStyle {
    /// Error under the toolbar: red tint, bottom hairline, red warning glyph.
    static func error(_ palette: Palette) -> BannerStyle {
        BannerStyle(
            systemImage: SymbolName.error,
            iconColor: palette.systemRed,
            textColor: nil,
            background: palette.errorBannerBackground,
            border: palette.errorBannerBorder,
            shape: .bar,
            font: Typography.callout
        )
    }

    /// Calm yellow notice (terminal fallback environment).
    static func notice(_ palette: Palette) -> BannerStyle {
        BannerStyle(
            systemImage: SymbolName.notice,
            iconColor: palette.secondaryLabel,
            textColor: nil,
            background: palette.noticeBackground,
            border: nil,
            shape: .bar,
            font: Typography.callout
        )
    }

    /// Merge or rebase in progress (`systemImage` is the operation's glyph), semibold as the Kite Sky design.
    static func gitOperation(systemImage: String, palette: Palette) -> BannerStyle {
        BannerStyle(
            systemImage: systemImage,
            iconColor: palette.gitOperationText,
            textColor: palette.gitOperationText,
            background: palette.gitOperationBannerBackground,
            border: palette.gitOperationBannerBorder,
            shape: .inset,
            font: Typography.gitOperationBanner
        )
    }
}
