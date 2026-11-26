# Scope added by the user: tree context menu and code editor
- **Date:** 2026-10-30
- **Author:** User (per the title)

- **Decision (user):** a full context menu on the file tree: Reveal in Finder, Open with Default App, Copy Path, Copy Relative Path, Open Terminal Here, New File, New Folder, Rename, and Move to Trash (with a confirmation dialog, §5).
- **Decision (user):** a code viewer **and editor** now. This reverses PROMPT-phase1 line 16 ("No editor yet"). It goes in the `EditorKit` package listed in CLAUDE.md §2. No new dependencies.
