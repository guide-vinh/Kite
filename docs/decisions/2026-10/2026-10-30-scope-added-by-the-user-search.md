# Scope added by the user: search
- **Date:** 2026-10-30
- **Author:** User (per the title)

- **Decision (user):** Quick Open (⌘P) finds files and folders by name with fuzzy matching. Find in Files (⇧⌘F) searches file contents across the project and opens results at the right line. This reverses the "search" item in the PROMPT-phase1 Scope OUT list (line 37).
- **Supervisor choices:** content search uses the git CLI that is already required (`git grep`, with a FileManager walk as the fallback in non-repo folders); there are no new dependencies. Results open in the editor tabs from step 18.
