import CoreKit
import Foundation

/// What a terminal pill shows of its tab's agent state (`TerminalTab.agentState`, step 50 A3) and what VoiceOver says
/// of its marks. **Working**: a quiet ring around the leading mark (the agent's glyph, or the running dot for any other
/// program that reports OSC 9;4 progress); never on an exited or not started tab. **Needs you**: the bell mark's
/// symbol after the title (`bell.fill` in `AccentText`, the one "this tab wants you" mark), shown also for a plain
/// bell mark. Pure (`TerminalPillAgentMarksTests`). `bundle` selects the `Terminal` string table.
enum TerminalPillAgentMarks {
    /// The "working" ring: `progress` 0…100 draws that share of the ring, `nil` an indeterminate (turning) arc.
    struct Working: Sendable, Equatable {
        let progress: Int?
    }

    /// The ring for `state`, or `nil` (not working, or no mark to put it around).
    static func working(state: TerminalAgentState, mark: TerminalPillMark) -> Working? {
        guard case let .working(progress) = state else {
            return nil
        }
        switch mark {
        case .none, .exited: return nil
        case .running, .agent: break
        }
        return Working(progress: progress)
    }

    /// The leading mark's label: "Claude Code running", "Codex running", "Running" or "Exited", with ", working" (and
    /// the percentage) while the ring shows; `nil` without a mark.
    static func markLabel(
        mark: TerminalPillMark, working: Working?,
        bundle: Bundle = .main, locale: Locale = .current
    ) -> String? {
        let text = { (key: String.LocalizationValue) in
            String(localized: key, table: "Terminal", bundle: bundle, locale: locale)
        }
        let base: String
        switch mark {
        case .none: return nil
        case .exited: base = text("terminal.tab.exited")
        case .running: base = text("terminal.tab.running")
        case .agent(.claude): base = text("terminal.tab.claude")
        case .agent(.codex): base = text("terminal.tab.codex")
        }
        guard let working else {
            return base
        }
        let state = workingLabel(working, bundle: bundle, locale: locale)
        return String(
            localized: "terminal.tab.markState", defaultValue: "\(base), \(state)",
            table: "Terminal", bundle: bundle, locale: locale
        )
    }

    /// "Working" or "Working, 40%".
    static func workingLabel(_ working: Working, bundle: Bundle = .main, locale: Locale = .current) -> String {
        guard let progress = working.progress else {
            return String(localized: "terminal.tab.working", table: "Terminal", bundle: bundle, locale: locale)
        }
        let percent = (Double(progress) / Layout.terminalAgentFullProgress).formatted(.percent.locale(locale))
        return String(
            localized: "terminal.tab.workingProgress", defaultValue: "Working, \(percent)",
            table: "Terminal", bundle: bundle, locale: locale
        )
    }

    /// Whether the pill shows the bell mark after its title: the tab needs the user, or its bell rang.
    static func showsAttentionMark(bellMarked: Bool, state: TerminalAgentState) -> Bool {
        state == .needsAttention || bellMarked
    }

    /// The bell mark's label: "Needs you" while the tab needs the user, "Bell rang" for a bell mark alone; `nil`: no
    /// mark.
    static func attentionLabel(
        bellMarked: Bool, state: TerminalAgentState, bundle: Bundle = .main, locale: Locale = .current
    ) -> String? {
        if state == .needsAttention {
            return String(localized: "terminal.tab.needsYou", table: "Terminal", bundle: bundle, locale: locale)
        }
        return bellMarked
            ? String(localized: "terminal.tab.bell", table: "Terminal", bundle: bundle, locale: locale) : nil
    }
}
