# Secure input at password prompts (KX-SKE; Supervisor decision)
- **Date:** 2026-11-21
- **Author:** KX-SKE; Supervisor decision

- **While the focused terminal is at a password prompt, Kite turns on macOS Secure Event Input** (as Terminal.app's
  Secure Keyboard Entry), and the tab's pill shows a lock. A password prompt is the pty's termios with `ECHO` off and
  `ICANON` on, read with `tcgetattr` on the master (both engines). Reason: KX-PW showed the Kite engine sends the
  right bytes; an event-tap typing tool (OpenKey, Vietnamese Telex) changed the PO's typed passphrase unseen.
- **Setting:** Settings → Shell → "Secure input at password prompts", on by default (`terminal.secureInputAtPasswordPrompts`).
- **One owner** (`TerminalSecureInputCoordinator`) makes the counted, process-wide calls only on a change. It is on
  only while the requesting terminal is in the key window of the active app. Under tests and renders the composition
  root uses an inert controller.
- **The pty is read only for the focused tab**, after its output or typing (40 ms) and every 500 ms while at a prompt.
  It is not read on a timer otherwise. Trade-off: turning the setting on while a prompt is already waiting takes
  effect after the next key or output.
