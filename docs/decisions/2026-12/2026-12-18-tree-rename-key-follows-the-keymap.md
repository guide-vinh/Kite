# The Files tree's Rename key follows the keymap: ⇧F6 in the default JetBrains preset (ADR 0030 kept)
- **Date:** 2026-12-18
- **Author:** PO (Vinh), "đồng ý hết" to the Hub's proposal on 2026-12-18; recorded by the Supervisor

- **Context:** Live rows treekeys K01 and treeql Q00 expected Return to rename the selected tree row (FR-TREE-23). It
  never did in a release: the default JetBrains keymap (ADR 0030, PO-approved) binds Rename to ⇧F6 only. Branch k01
  959bd791 made Return rename in every preset; it overrides ADR 0030, so it went to the PO.
- **Decision:** keep ADR 0030. FR-TREE-23 now says the active preset's Rename key renames (⇧F6 under JetBrains, Return
  where a preset binds it). K01 and Q00 press ⇧F6 (`scripts/live-check/audit3/steps/treekeys/k1-basics.steps`,
  `treeql/q1-keys.steps`). No app code changes.
- **Alternatives considered:** (a) branch k01, Return renames in every preset: rejected, it changes a PO-approved
  keymap design. (c) a per-preset toggle: more settings for one key, not asked for.
- **Consequences:** branch k01 and k01-control are dropped. Users who expect Return to rename (Finder habit) must use ⇧F6
  or switch preset; the row menu's Rename… stays in every preset.
