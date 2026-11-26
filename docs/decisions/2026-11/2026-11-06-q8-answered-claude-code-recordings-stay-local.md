# Q8 answered: Claude Code recordings stay local
- **Date:** 2026-11-06
- **Author:** Not recorded.

- **User answer:** recordings may be made, but only kept on the user's machine.
- **Decision for T16:**
  - Recordings live in a gitignored folder and are never committed.
  - Replay tests that need them run locally only, and are skipped cleanly when the files are absent.
  - The procedure and the recorded result go in the T16 review.
  - Recordings use a throwaway project and are scrubbed (e-mail, names, paths, tokens) before use.
