# User decisions on step-17 open items
- **Date:** 2026-10-30
- **Author:** User (per the title)

- **F10c:** before closing a terminal tab or window, or quitting, ask for confirmation when a process other than the idle login shell is running in a terminal (for example `claude` or `npm run dev`), as Terminal.app does. An idle shell closes without asking. This amends FR-TERM-06.
- **F8:** rewrite `TerminalEnvironmentMatchTests` so it does not depend on the developer's login shell (a fake shell with a temporary rc file), and keep it in `make test`.
