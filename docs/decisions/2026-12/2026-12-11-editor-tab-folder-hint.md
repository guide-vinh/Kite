# Editor tabs with a repeated name show a folder hint
- **Date:** 2026-12-11
- **Author:** Supervisor (PO full authority 2026-11-24); recorded by Peer SMALLUX

- **Context:** BUGS-0117 (run 48736104649, a06 A3.script-3.png): two tabs titled "dropped.txt" from different folders
  could not be told apart.
- **Decision:** as in VS Code, when two or more files of one name are open in a window (both panes, file, diff and
  image tabs; a file and its diff count once), each such chip shows a folder hint after the name in `SecondaryLabel`
  at regular weight, which gives way before the name (`Layout.editorTabHintGap`, `Layout.editorTabHintPriority`).
  The hint is the parent folder, or as many enclosing folders as it takes to tell the file from the others
  ("a/src" / "b/src"). Names that do not repeat get no hint. Pure rule: `EditorTabFolderHint.hints(for:)`; the
  VoiceOver label reads "<name>, in <folder>" (`editor.tab.accessibility.folder`, EN and VI); the tooltip is the
  project-relative path, which holds the hint.
- **Alternatives considered:** the whole relative path in the chip (too wide for the strip); a hint on every tab (noise
  for the common case); a uniform hint depth per name group (longer hints than needed).
- **Consequences:** a hint appears or goes as tabs open and close; widths kept under the pointer
  (`TabStripWidthFreeze`) re-flow when it leaves. Proof: `EditorTabFolderHintTests`, `EditorLocalizationTests`, and
  rows U03–U05 of `scripts/live-check/audit3/steps/smallux/u01-trash-hint.steps`.
