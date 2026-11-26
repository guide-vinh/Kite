# User requests: UI text size, git management (step 28, step 29)
- **Date:** 2026-11-06
- **Author:** User (per the title)

- **Step 28, UI text size.** The user asked for a choice of UI text size in Settings › Appearance (Small / Medium / Large / Extra Large) that applies to the whole UI. The terminal and editor keep their own font sizes.
- **Step 29, git management.** The user reported that "main" appears twice and clicking it does nothing. The user chose the scope **branches + diff + commit**:
  - a branch popup (from a click on the branch name) to search, switch and create branches;
  - a per-file diff view;
  - stage and unstage, plus a commit message and commit, in Changes.
  - Destructive actions such as discard always require a confirmation (CLAUDE.md §5).
  - **Out of scope:** fetch, pull, push and remote branches. The app's no-network rule stays in force.
  - **Switching with uncommitted changes:** carry them like `git switch`. If git refuses because of conflicts, show the error and offer "Stash and switch" behind a confirmation.
  - **UI:** remove the duplicate branch line in Changes. The branch under the project name becomes the clickable entry point.
- **Plan:**
  1. Step 29 starts with a Fable design spec (branch popup, diff view, commit area, confirmations) and the GitKit service layer in parallel.
  2. The UI Lead follows once the spec exists.
