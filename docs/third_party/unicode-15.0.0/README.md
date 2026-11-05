# Unicode Character Database 15.0.0 — width data

Data files only, used at development time by `scripts/generate-unicode-width.py` to produce the checked-in
`Packages/TerminalKit/Sources/TerminalCore/Unicode/UnicodeWidthTable.swift` (ADR 0031 D4, DECISIONS 2026-11-04 Q6).
The app never reads these files and never fetches anything; the generator never touches the network.

Version 15.0.0 is the Unicode version of macOS 14, the oldest macOS Kite supports.

| File | Source URL | SHA-256 |
|---|---|---|
| `EastAsianWidth.txt` | https://www.unicode.org/Public/15.0.0/ucd/EastAsianWidth.txt | `743e7bc435c04ab1a8459710b1c3cad56eedced5b806b4659b6e69b85d0adf2a` |
| `emoji-data.txt` | https://www.unicode.org/Public/15.0.0/ucd/emoji/emoji-data.txt | `29071dba22c72c27783a73016afb8ffaeb025866740791f9c2d0b55cc45a3470` |
| `LICENSE.txt` | https://www.unicode.org/license.txt (Unicode License V3) | `e7a93b009565cfce55919a381437ac4db883e9da2126fa28b91d12732bc53d96` |

Downloaded once on 2026-11-05 with `curl -fsSL` by the T4 Lead. The files are unchanged; do not edit them.
To move to another Unicode version, download the same two files from that version's `ucd` path into a new folder,
update the paths and hashes in the generator, re-run `make unicode-width`, and review the table diff.
