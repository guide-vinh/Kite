import AppKit
@testable import Kite

/// The app chrome drawn on the terminal surface when the terminal theme differs from the app theme: the app theme's
/// text colours on the terminal theme's `TerminalBackground`. The terminal panel's surround follows the terminal
/// theme (`TerminalPanelView`) while this chrome keeps the app theme, so every (app theme, terminal theme) pair is
/// shipped and asserted (`UIContrastGuardTests`). Where the two themes are the same, the pairs equal asserted
/// `UIContrastPairs`.
///
/// Sources (views): `TerminalEmptyStateView` / `TerminalErrorView` (`EmptyStateView`: label title, secondary
/// message and glyph), `TerminalLoadingView` (secondary), `TerminalExitBarView` (secondary on the bar material over
/// the terminal surface, measured as on the surface, as the asserted guard does), `TerminalFallbackNoticeView`
/// (label on `NoticeBackground`, secondary glyph). The active tab title is drawn on `TabStripBackground` in the
/// current views (`TerminalTabBarView`); it is measured on the terminal surface too, as the design merges the active
/// tab into that surface (`Palette.terminalBackground` of the terminal theme).
@MainActor
enum CrossThemeTerminalPairs {
    typealias Surface = UIContrastBackdrops

    /// One pair: its name, threshold and the colours for (app scope, terminal theme).
    struct Pair {
        let name: String
        let threshold: Double
        let colors: @MainActor (ContrastScope, ThemeID) throws -> (RGBA, [RGBA])

        @MainActor
        func ratio(app scope: ContrastScope, terminal: ThemeID) throws -> Double {
            let (foreground, layers) = try colors(scope, terminal)
            return WCAGContrast.ratio(foreground: foreground, layers: layers)
        }
    }

    static var all: [Pair] {
        [
            Pair(
                name: "Active tab title, empty-state title (label on terminal surface)",
                threshold: WCAGContrast.text
            ) {
                try (Surface.label($0), [Surface.terminal($0.with(theme: $1))])
            },
            Pair(name: "Loading, empty state, exit bar (secondary on terminal surface)", threshold: WCAGContrast.text) {
                try (Surface.secondary($0), [Surface.terminal($0.with(theme: $1))])
            },
            Pair(name: "Fallback notice text (label on notice on terminal surface)", threshold: WCAGContrast.text) {
                try (
                    Surface.label($0),
                    [Surface.terminal($0.with(theme: $1)), Surface.asset(.noticeBackground, $0)]
                )
            },
            Pair(
                name: "Fallback notice glyph (secondary on notice on terminal surface)",
                threshold: WCAGContrast.nonText
            ) {
                try (
                    Surface.secondary($0),
                    [Surface.terminal($0.with(theme: $1)), Surface.asset(.noticeBackground, $0)]
                )
            },
        ]
    }

    /// One measurement: a pair in an app theme on a terminal theme.
    struct Measurement {
        let pair: String
        let threshold: Double
        let app: ContrastScope
        let terminal: ThemeID
        let ratio: Double

        var passes: Bool {
            ratio >= threshold
        }
    }

    /// Every pair for every app theme × terminal theme × appearance.
    static func measureAll() throws -> [Measurement] {
        var result: [Measurement] = []
        for scope in ContrastScope.all {
            for terminal in ThemeID.allCases {
                for pair in all {
                    let ratio = try pair.ratio(app: scope, terminal: terminal)
                    result.append(Measurement(
                        pair: pair.name, threshold: pair.threshold, app: scope, terminal: terminal, ratio: ratio
                    ))
                }
            }
        }
        return result
    }
}
