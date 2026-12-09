# The live-pointer job is green when it measured; failed rows go to its artifact
- **Date:** 2026-12-09
- **Author:** Supervisor, on the PO's word: "em có thể check log thành artifact lỗi chứ đừng để actions fail làm vậy nó bị ngược logic"

- **Context:** `2026-12-09-live-pointer-job-is-red-on-a-failed-row.md` made the job red for every FAIL or NOT RUN row. The same day the
  PO saw a page of red runs: diagnostic runs that found what they looked for, controls that were meant to fail, and checks
  of the app. A red run no longer said whether anything was wrong with the run itself.
- **Decision:** This replaces the colour rule of that record; `requested.txt` and `pointer-verdict.py` stay.
  - The job is green when it ran to its end, whatever the rows say: a check that failed and a part that stopped on the way
    (its rows NOT RUN) are results. It is red only when nothing could be measured: checkout, build or the harness's setup
    failed (exit 3 or another error of the harness itself). PO, same day: "hành động chạy thì chạy done là chạy xong hết còn
    trong lúc chạy test fail case nào thì log lỗi lại".
  - The rows are in the job summary (FAIL and NOT RUN rows also as warnings) and in the evidence artifact: `verdict.txt` for every
    row and `failures.txt` for FAIL and NOT RUN rows only.
  - Failed rows still block: `scripts/handover-check.sh` (H19 to H21) reads the rows itself and refuses a hand-over with a FAIL or
    NOT RUN row that the brief has not accepted. Nobody reads the job's colour as a result.
- **Reason:** the colour says whether the run worked; the rows say whether Kite works. Mixing them made the PO read red as broken.
- **Consequences:** diagnostic branches no longer need their own workflow change to stay green. Reports quote rows from the
  artifact, as before.
