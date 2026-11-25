import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// G6: what a session row shows of its context over time and near the window (`MenuBarSessionRules.contextHistory`,
/// `isNearWindow`), its warning text and its VoiceOver part in English and Vietnamese. Unknown usage shows nothing.
struct MenuBarContextHistoryTests {
    private static let start = ContinuousClock.now
    private static let harbor = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)

    private static func usage(_ used: Int, window: Int? = 200_000) -> AgentContextUsage {
        AgentContextUsage(usedTokens: used, windowTokens: window)
    }

    private static func samples(_ used: [Int], window: Int? = 200_000) -> [AgentContextSample] {
        used.enumerated().map { index, tokens in
            AgentContextSample(at: start + .seconds(30 * index), usage: usage(tokens, window: window))
        }
    }

    private static func row(context: AgentContextUsage?, samples: [AgentContextSample] = []) -> MenuBarSessionRow {
        let tab = MenuBarTabFacts(
            tabID: UUID(), title: "✳ fix the login", agent: .claude, agentState: .idle, bellMarked: false,
            stateSince: nil, seenSince: nil,
            facts: AgentSessionFacts(status: .idle, model: "claude-opus-5-5", context: context),
            contextSamples: samples
        )
        let project = MenuBarProjectFacts(url: harbor, name: "harbor", branch: nil, agentTabs: [tab])
        return MenuBarSessionRow(
            project: project, tab: tab,
            moment: MenuBarMoment(instant: start, date: Date(timeIntervalSinceReferenceDate: 0))
        )
    }

    @Test func theHistoryEndsAtTheCurrentContext() {
        let row = Self.row(context: Self.usage(150_000), samples: Self.samples([40000, 100_000]))
        #expect(row.contextHistory == [0.2, 0.5, 0.75])
        let same = Self.row(context: Self.usage(100_000), samples: Self.samples([40000, 100_000]))
        #expect(same.contextHistory == [0.2, 0.5], "the current value is the last sample")
    }

    @Test func tooFewPointsDrawNoLine() {
        #expect(Self.row(context: Self.usage(100_000)).contextHistory.isEmpty, "the current value alone")
        #expect(Self.row(context: Self.usage(100_000), samples: Self.samples([100_000])).contextHistory.isEmpty)
        #expect(Self.row(context: Self.usage(100_000), samples: Self.samples([40000])).contextHistory.count == 2)
    }

    @Test func unknownUsageShowsNoHistoryAndNoWarning() {
        let samples = Self.samples([170_000, 180_000])
        let unknown = Self.row(context: nil, samples: samples)
        #expect(unknown.contextHistory.isEmpty, "no fake zero")
        #expect(!unknown.isNearWindow)
        let noWindow = Self.row(context: Self.usage(190_000, window: nil), samples: samples)
        #expect(noWindow.contextHistory.isEmpty)
        #expect(!noWindow.isNearWindow)
        let exceeded = Self.row(context: Self.usage(250_000), samples: samples)
        #expect(exceeded.context?.windowTokens == nil, "an exceeded window is not trusted")
        #expect(exceeded.contextHistory.isEmpty)
        #expect(!exceeded.isNearWindow)
    }

    @Test func theWarningStartsAtTheNamedThreshold() {
        let window = 1_000_000
        let threshold = Int(Double(window) * Limits.agentContextNearWindowFraction)
        #expect(!Self.row(context: Self.usage(threshold - 1, window: window)).isNearWindow)
        #expect(Self.row(context: Self.usage(threshold, window: window)).isNearWindow)
        #expect(Self.row(context: Self.usage(window, window: window)).isNearWindow, "a full window")
        #expect(Limits.agentContextNearWindowFraction == Limits.menuBarContextWarningFraction, "where the bar turns")
    }

    @Test(arguments: [
        (
            "en", "Near limit", "context near the limit",
            "Claude Code in harbor, fix the login, Idle, context 90%, 180k of 200k tokens, context near the limit, "
                + "Opus 5.5"
        ),
        (
            "vi", "Gần giới hạn", "ngữ cảnh gần giới hạn",
            "Claude Code trong harbor, fix the login, Đang nghỉ, ngữ cảnh 90%, 180k trên 200k token, "
                + "ngữ cảnh gần giới hạn, Opus 5.5"
        ),
    ])
    func theWarningReadsAndIsSpoken(language: String, text: String, spoken: String, label: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        #expect(MenuBarRowText.nearWindow(bundle: bundle, locale: locale) == text)
        #expect(MenuBarRowAccessibility.nearWindow(bundle: bundle, locale: locale) == spoken)
        let near = Self.row(context: Self.usage(180_000))
        #expect(MenuBarRowAccessibility.label(of: near, now: Self.start, bundle: bundle, locale: locale) == label)
        let below = Self.row(context: Self.usage(120_000))
        let belowLabel = MenuBarRowAccessibility.label(of: below, now: Self.start, bundle: bundle, locale: locale)
        #expect(!belowLabel.contains(spoken))
    }

    @Test func theSparklinePathSpansItsBoxOnAFixedScale() {
        let rect = CGRect(x: 0, y: 0, width: 40, height: 10)
        let path = MenuBarSparklineShape(points: [0, 0.5, 1]).path(in: rect)
        #expect(path.boundingRect == rect, "no context at the bottom, the full window at the top")
        #expect(MenuBarSparklineShape(points: [0.5]).path(in: rect).isEmpty, "one point is no line")
        let clamped = MenuBarSparklineShape(points: [-1, 2]).path(in: rect)
        #expect(clamped.boundingRect == rect)
    }
}
