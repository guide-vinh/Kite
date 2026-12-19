import CoreGraphics
import Foundation

/// ATTENTION (PLAN-021 track 3): whether the tab a jump went to is the one the user sees and types into, as a user
/// would judge it: the copy's keyboard is in a terminal (its focused element is a terminal text area) whose text holds
/// the tab's marker (a stub's start line, `--name beta`, or its resume line), that terminal is shown in its window (a
/// frame of real size inside the window: its host container, panel or editor area, is not hidden), and no sessions
/// board card shows any more. The selected tab buttons are evidence only (a stub's tab is named by its title glyph,
/// not by its `--name`). Pure.
public struct AttentionFocusJudge: Sendable, Equatable {
    /// What was read from the copy.
    public struct Reading: Sendable, Equatable {
        /// The focused element is a terminal text area (role and label).
        public let focusIsTerminal: Bool
        /// The focused terminal's text.
        public let terminalText: String
        /// The focused terminal's frame and its window's frame (screen points).
        public let terminalFrame: CGRect?
        public let windowFrame: CGRect?
        /// The labels of the selected tab buttons (panel pills and editor-area terminal tabs) in the focused window.
        public let selectedTabs: [String]
        /// A sessions board card still shows rows.
        public let boardShows: Bool

        public init(
            focusIsTerminal: Bool, terminalText: String, terminalFrame: CGRect?, windowFrame: CGRect?,
            selectedTabs: [String], boardShows: Bool
        ) {
            self.focusIsTerminal = focusIsTerminal
            self.terminalText = terminalText
            self.terminalFrame = terminalFrame
            self.windowFrame = windowFrame
            self.selectedTabs = selectedTabs
            self.boardShows = boardShows
        }
    }

    /// A terminal smaller than this (points, each side) is not shown: a collapsed or hidden host.
    public static let minimumShownSide: CGFloat = 40
    /// How far (points) a terminal's frame may stick out of its window's (rounding).
    public static let frameSlack: CGFloat = 1

    /// The text the tab's terminal shows, e.g. `--name beta`.
    public let marker: String

    public init(marker: String) {
        self.marker = marker
    }

    /// `nil` when the reading shows the tab focused and visible; else what is wrong, for the verdict.
    public func problem(in reading: Reading) -> String? {
        guard !reading.boardShows else { return "the sessions board card still shows" }
        guard reading.focusIsTerminal else { return "the keyboard is not in a terminal" }
        guard Self.shows(reading.terminalText, marker)
        else { return "the focused terminal does not show \"\(marker)\"" }
        guard let terminal = reading.terminalFrame, let window = reading.windowFrame,
              terminal.width >= Self.minimumShownSide, terminal.height >= Self.minimumShownSide,
              window.insetBy(dx: -Self.frameSlack, dy: -Self.frameSlack).contains(terminal)
        else {
            return "the focused terminal is not shown in its window"
        }
        return nil
    }

    /// The cheap part polled while timing a jump: the keyboard is in the tab's terminal.
    public func keyboardArrived(focusIsTerminal: Bool, terminalText: String) -> Bool {
        focusIsTerminal && Self.shows(terminalText, marker)
    }

    /// Whether `text` holds `marker` once blanks and line breaks are dropped on both sides: a terminal's AX text has a
    /// line break at every soft wrap, so a long start line in a narrow tab splits the marker (hosted run 47575512631:
    /// `--name alder-` / `sup` beside the dashboard).
    public static func shows(_ text: String, _ marker: String) -> Bool {
        squeezed(text).contains(squeezed(marker))
    }

    private static func squeezed(_ text: String) -> String {
        String(text.unicodeScalars.filter { !CharacterSet.whitespacesAndNewlines.contains($0) }.map(Character.init))
    }

    /// Whether a measured click-to-result time is within `budget` (A8: `Limits.attentionJumpBudget`).
    public static func withinBudget(_ elapsed: Duration, budget: Duration) -> Bool {
        elapsed <= budget
    }
}
