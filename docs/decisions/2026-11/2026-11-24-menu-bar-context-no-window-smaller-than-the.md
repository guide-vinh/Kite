# Menu bar context: no window smaller than the tokens in use (S52 review 3b)
- **Date:** 2026-11-24
- **Author:** Lead S52-2, on Peer 3's evidence.

- **Who:** Lead S52-2, on Peer 3's evidence.
- **Context:** the render showed "100% · 1.2M/1M". Evidence (structure only, `docs/slp/reports/S52-peer-3.md`): the
  catalog gives Opus 5.5 1M and Haiku 4.5 200k; the real peak usage seen is 967,538 for Opus 5.5; the usage sum
  (input + cache creation + cache read) is not double-counted. The cause was Peer 2's fixture only.
- **Decision:** when the tokens in use exceed the window, the window is not trusted: the row shows tokens only, no bar
  and no percentage; nothing ever shows over 100%. Fixtures use catalog windows.
- **Alternatives considered:** clamp at 100% (hides a wrong window); guess a 1M window (D1 forbids guessing); change
  CoreKit's `fraction` (the text would still print "1.2M/1M").
- **Consequences:** a model the catalog lists with too small a window shows tokens only until the catalog knows it.
