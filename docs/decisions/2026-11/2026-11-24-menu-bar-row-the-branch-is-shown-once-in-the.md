# Menu bar row: the branch is shown once, in the group header (S52 review 3a)
- **Date:** 2026-11-24
- **Author:** Supervisor (PO full authority 2026-11-24), on the Lead's proposal (Peer 3's suggestion).

- **Who:** Supervisor (PO full authority 2026-11-24), on the Lead's proposal (Peer 3's suggestion).
- **Context:** the Supervisor's review of the states render: branches cut in the middle to different widths, stealing
  width from the title. Peer 3 moved the branch to the end of line 2, but it still repeated on every row of a project
  at different cut widths and cut "Running Bash" to "Running Ba…". The branch is the workspace's HEAD, not a
  per-session fact.
- **Decision:** the branch shows once in the group header ("project · branch", cut at its end). Only when the header is
  dropped (one session named as its project) does it show on that row's line 2, after the facts. Line 2 never cuts the
  activity text ("Running Bash", the wait reason) because of the branch. VoiceOver keeps the branch on every row.
- **Alternatives considered:** (B) keep the branch on every row's line 2: rejected, it repeats a workspace value per
  row and steals width; a fixed-width branch per row (cuts the wait reason); mid-cut on line 1 (the original defect).
- **Consequences:** rows gain width for the title and activity; a header-less project still shows its branch.
