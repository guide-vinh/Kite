# Vietnamese strings say "thư mục", never "folder"
- **Date:** 2026-11-27
- **Author:** Supervisor, PO full authority 2026-11-24; recorded by Peer RV-REL2

- **Context:** RV-REL item 5 (`docs/slp/reports/RV-REL.md`): the coordinator (agent tổng) and hub strings said
  "folder" in Vietnamese ("Folder agent tổng", "Chọn folder khác…"), while every other VI string says "thư mục". The
  mix shows in Settings > General > AI agents, the handoff sheet, the coordinator alerts and the rail's help.
- **Decision:** every Vietnamese value in every String Catalog (`App/Resources/*.xcstrings`,
  `Packages/*/Sources/**/*.xcstrings`) uses "thư mục" for folder. The 13 VI values that said "folder" now say
  "thư mục" ("Folder" → "Thư mục" at the start of a sentence or label). `AppTests/VietnameseWordingTests.swift` reads
  every catalog from source and fails if any VI value contains "folder" (case-insensitive). No exception is named.
  Other English loanwords in these strings ("Hub", "project", "file") are out of this decision and stay.
- **Alternatives considered:** keep "folder" in the coordinator strings, as the term the PO uses with agents. Rejected:
  the rest of the VI interface says "thư mục", and one product should use one word for one thing.
- **Consequences:** a new VI string with "folder" fails `make test`. If a real exception appears (for example a
  literal file or command name), name it in the test with a comment and a new decision.
