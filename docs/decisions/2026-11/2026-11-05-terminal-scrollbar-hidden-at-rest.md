# Terminal scrollbar hidden at rest (user request)
- **Date:** 2026-11-05
- **Author:** user request

- Both engines: SwiftTerm's built-in scroller hidden from Kite's subclass (no patch, pin unchanged), grid uses full width; one shared knob-only scroller (`.legacy` style with track drawing off — an `.overlay` scroller outside `NSScrollView` draws an opaque track), shown on scroll / pointer near edge, fades, follows the system "Show scroll bars" setting live. Supervisor gate on main: exit 0 (TerminalKit 532, App 1272). Not checked live.
