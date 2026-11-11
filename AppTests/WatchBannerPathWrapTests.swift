import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Brief 43 Peer 5 item 1: the watcher banner keeps its quoted path in one piece. At the minimum window the Vietnamese
/// banner wrapped inside the path ("trong “/" / "Developer/Kite”.", `mw-medium-min-vi-light`). The banner now draws
/// `WatchFailure.bannerText` (the path glued, `LineBreakGlue`), so the path may move to the next line as a whole but
/// is never split. Checked on the real banner's geometry: the frame SwiftUI gives the selectable message (its AppKit
/// interaction view), with the text laid out at that width in the banner's font by Core Text's typesetter (the line
/// count must match the frame's height, so the model is the drawn layout); at every UI text size, English and
/// Vietnamese, the minimum window with no rail (the `mw-*` renders) and with the collapsed rail. The control lays the
/// unglued text out with the same typesetter at every width: it does break inside the path, so the check can fail.
@MainActor
struct WatchBannerPathWrapTests {
    private nonisolated static let locales = [Locale(identifier: "en"), Locale(identifier: "vi")]
    /// Added to the message's drawn width before laying it out again (frames are rounded to half points).
    private static let widthTolerance: CGFloat = 0.5

    /// The banner's font (`BannerStyle.error`: `Typography.callout`) at `textSize`.
    private static func font(_ textSize: UITextSize) -> NSFont {
        NSFont.systemFont(ofSize: textSize.scale.textSize(Typography.callout.size))
    }

    /// One banner as drawn: the frame SwiftUI gave its selectable message, and the message.
    private struct Banner {
        let frame: NSRect
        let text: String
    }

    /// A text's lines at a width: where each line after the first starts (UTF-16 offsets), and the line height.
    private struct Lines: CustomStringConvertible {
        let starts: [Int]
        let lineHeight: CGFloat

        var description: String {
            "lines starting at \(starts), line height \(lineHeight)"
        }
    }

    @Test func gluingKeepsTheTextAndAddsJoinersOnly() {
        let path = "~/My Projects/Kite"
        let glued = LineBreakGlue.glued(path)
        #expect(LineBreakGlue.unglued(glued) == path)
        #expect(glued.unicodeScalars.count == 2 * path.unicodeScalars.count + 1)
        #expect(glued.hasPrefix(LineBreakGlue.wordJoiner) && glued.hasSuffix(LineBreakGlue.wordJoiner))
        #expect(LineBreakGlue.glued("").isEmpty)
        let failure = SnapshotProject.watchFailure
        #expect(LineBreakGlue.unglued(failure.bannerText()) == failure.message())
        #expect(failure.bannerText().contains(LineBreakGlue.glued("/Developer/Kite")))
    }

    @Test(arguments: UITextSize.allCases, [false, true])
    func thePathIsNeverSplitAtTheMinimumWindow(textSize: UITextSize, withRail: Bool) async throws {
        for locale in Self.locales {
            let context = "\(textSize), rail \(withRail), \(locale.identifier)"
            try await withBanner(textSize: textSize, withRail: withRail, locale: locale) { banner in
                // The message's frame hugs its widest line; the tolerance keeps rounding from wrapping that line.
                let lines = Self.lines(
                    of: banner.text, font: Self.font(textSize), width: banner.frame.width + Self.widthTolerance
                )
                // The model agrees with the drawn banner: as many lines as the message's frame is high.
                let drawnLines = Int((banner.frame.height / lines.lineHeight).rounded())
                #expect(drawnLines == lines.starts.count + 1, "\(context): \(lines) vs frame \(banner.frame)")
                let path = try #require(Self.quotedPathRange(in: banner.text), "\(context): no quoted path")
                let inside = lines.starts.filter { path.contains($0) }
                #expect(inside.isEmpty, "\(context): a line starts inside the path at \(inside) of \(banner.text)")
            }
        }
    }

    /// The control: the same typesetter, every width from the path's own to the whole message's, Medium. Unglued, the
    /// path breaks after a "/" at some widths (the defect, in both languages); glued, at none.
    @Test(arguments: locales)
    func onlyTheGlueKeepsThePathWhole(locale: Locale) throws {
        let failure = SnapshotProject.watchFailure
        let bundle = LocalizedBundle.bundle(for: locale)
        let glued = failure.bannerText(bundle: bundle, locale: locale)
        let plain = failure.message(bundle: bundle, locale: locale)
        let font = Self.font(.medium)
        let pathWidth = ceil(("“/Developer/Kite”." as NSString).size(withAttributes: [.font: font]).width)
        let fullWidth = ceil((plain as NSString).size(withAttributes: [.font: font]).width)
        var plainSplits: [Int] = []
        for width in stride(from: pathWidth, through: fullWidth, by: 1) {
            let gluedPath = try #require(Self.quotedPathRange(in: glued))
            let gluedStarts = Self.lines(of: glued, font: font, width: width).starts
            #expect(!gluedStarts.contains { gluedPath.contains($0) }, "glued split at \(width) pt: \(gluedStarts)")
            let plainPath = try #require(Self.quotedPathRange(in: plain))
            if Self.lines(of: plain, font: font, width: width).starts.contains(where: { plainPath.contains($0) }) {
                plainSplits.append(Int(width))
            }
        }
        #expect(!plainSplits.isEmpty, "\(locale.identifier): the unglued path never splits; the control is weak")
    }

    // MARK: Helpers

    private func withBanner(
        textSize: UITextSize, withRail: Bool, locale: Locale, _ body: (Banner) throws -> Void
    ) async throws {
        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)))
        let workspace = try #require(await project.open())
        let rail = ProjectRailFixture()
        let scale = textSize.scale
        let content = ProjectWindowContent(viewModel: workspace)
            .environment(\.projectRail, withRail ? rail.rail : nil)
            .environment(\.locale, locale)
            .appTheme(TextSizeSnapshotTests.theme(textSize))
        let width = withRail ? rail.rail.windowMinWidth(at: scale) : scale.length(Layout.windowMinWidth)
        let size = NSSize(width: width, height: scale.length(Layout.windowMinHeight))
        let window = SnapshotRenderer.window(with: content, appearance: .aqua, size: size)
        workspace.errors.report(SnapshotProject.watchFailure)
        let bundle = LocalizedBundle.bundle(for: locale)
        let expected = SnapshotProject.watchFailure.bannerText(bundle: bundle, locale: locale)
        let found = await Poll.until {
            window.layoutIfNeeded()
            return Self.frame(showing: expected, in: window) != nil
        }
        #expect(found, "no banner showing \(expected)")
        if let frame = Self.frame(showing: expected, in: window) {
            try body(Banner(frame: frame, text: expected))
        }
        rail.stop()
        await project.close()
        window.close()
    }

    /// The frame of the view SwiftUI puts over the selectable `text` (its accessibility value), in window coordinates.
    private static func frame(showing text: String, in window: NSWindow) -> NSRect? {
        var pending = window.contentView.map { [$0] } ?? []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if !view.isHiddenOrHasHiddenAncestor, view.accessibilityValue() as? String == text, view.frame.width > 0 {
                return view.convert(view.bounds, to: nil)
            }
            pending += view.subviews
        }
        return nil
    }

    /// The characters from just after "“" to the closing "”": a line starting at any of them splits the quoted path.
    private static func quotedPathRange(in text: String) -> ClosedRange<Int>? {
        let units = Array(text.utf16)
        guard let open = units.firstIndex(of: "“".utf16.first ?? 0),
              let close = units.lastIndex(of: "”".utf16.first ?? 0), close > open
        else {
            return nil
        }
        return open + 1 ... close
    }

    /// `text` broken into lines by Core Text's typesetter (what SwiftUI's `Text` draws with) in `font` at `width`.
    /// Not TextKit 1's layout manager: it broke the glued text earlier than the drawn banner (measured).
    private static func lines(of text: String, font: NSFont, width: CGFloat) -> Lines {
        let attributed = NSAttributedString(string: text, attributes: [.font: font])
        let typesetter = CTTypesetterCreateWithAttributedString(attributed)
        var starts: [Int] = []
        var start = 0
        while start < attributed.length {
            let count = CTTypesetterSuggestLineBreak(typesetter, start, Double(width))
            guard count > 0 else {
                break
            }
            start += count
            if start < attributed.length {
                starts.append(start)
            }
        }
        return Lines(starts: starts, lineHeight: NSLayoutManager().defaultLineHeight(for: font))
    }
}
