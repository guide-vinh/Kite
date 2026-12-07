# When account usage is near its limit, old or over, and how the week shows beside the icon
- **Date:** 2026-12-07
- **Author:** Lead "usage"; the PO chose option A (icon and 5-hour percentage); the weekly rule is the Supervisor's addition.

- **Context:** The approved picture shows the 5-hour percentage beside the menu bar icon. A weekly limit that is nearly used
  up stops work for longer, and the picture has no place for it.
- **Decision:**
  - **Near:** from 80 % (`Limits.accountUsageNearPercent`), where the panel's bars turn to the warning colour. Percentages
    round down: 99.6 % is not used up.
  - **The week beside the icon:** only near its limit, always named ("Week 92%", "Tuần 92%"), in place of a 5-hour number
    that is not near its own. With both near, both show ("91% · Week 96%"). The panel always shows both windows.
  - **Two tools:** the higher 5-hour percentage; the higher weekly one when it is near.
  - **Old:** 30 minutes (`Timing.accountUsageStaleAfter`) after the last API response of a session that reports the value:
    "~62%" and "Updated at". A response with the same percentage makes it current again; a status line that only runs
    again does not (ADR claude-status-line-recorder, "Age"). An old value near its limit keeps its warning: within a
    window usage only grows.
  - **Over:** from its reset time a window has no percentage ("–", "Reset 1:00 PM"); the menu bar changes at that moment, not
    at the next read. A tool whose windows are all over counts as no data.
  - **Keyboard focus in the panel:** with macOS keyboard navigation, every item shows the hover plate with a 2 pt accent ring
    on its edge, inside the panel. The system's ring lies outside the item, and the panel's sides cut it.
  - **Settings:** "Show account usage beside the menu bar icon", on by default, hides the number only.
- **Alternatives considered:** always both numbers (about 130 pt wide; a crowded menu bar hides items that do not fit); two
  small lines (9 pt text); a letter for the week ("W 92%": not clear, and another letter in Vietnamese).
- **Consequences:** The item is 22 pt to 130 pt wide. "~" can still show beside a current value when Kite cannot find the
  session's files, and while only subagents work for 30 minutes (their responses are in files Kite does not read).
