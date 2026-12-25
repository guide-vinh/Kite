# The evidence of finished work is deleted, and its size is checked at every merge
- **Date:** 2026-12-25
- **Author:** PO ("tạo hook check luôn đi"; "không chỉ riêng handoff, các thư mục kiểu làm như vậy cần xóa sau khi làm
  xong"); limit, places and what counts as finished chosen by the Supervisor

- **Context:** live checks leave screenshots in `docs/slp/handoff/work`, `build/evidence` and `build/hosted` (all
  gitignored). Nobody removed them after a release: over 3 GB on 2026-12-25, on a disk that was 95% full.
- **Decision:** before every push of main `scripts/clean-evidence.sh` deletes the images of tasks, and the downloaded
  runs, that nothing has changed since the latest release tag. Reports and logs stay, and so do folders with a `KEEP`
  file, folders named like a local branch, and the website's images. After every merge and before every push of main
  `scripts/check-evidence-size.sh` warns when what is left passes 500 MB (`git config kite.evidenceLimitMB`).
- **Alternatives considered:** deleting at the merge (a candidate's evidence is still needed until the release);
  refusing the push over the limit (it would hold up a release).
- **Consequences:** screenshots of a release cannot be looked at after it; old handovers can no longer be checked again.
