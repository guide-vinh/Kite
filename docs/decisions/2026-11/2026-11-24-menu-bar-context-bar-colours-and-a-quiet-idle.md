# Menu bar context bar colours and a quiet Idle chip (S52 review 3c, 3d)
- **Date:** 2026-11-24
- **Author:** Lead S52-2 (thresholds named in the Supervisor's review), built by Peer 3.

- **Who:** Lead S52-2 (thresholds named in the Supervisor's review), built by Peer 3.
- **Context:** the bar was one blue at 62%, 91% and 100%; in light mode the Idle chip outweighed Working.
- **Decision:** bar fill accent below 80%, the sun's amber (`SunText`) from 80%, the deleted red (`StatusDeletedText`)
  from 95% (`Limits.menuBarContextWarningFraction`, `…CriticalFraction`); tests check the mapping and 3:1 non-text
  contrast in every theme. The Idle chip is the hover plate with secondary text (AA test still passes).
- **Alternatives considered:** the commit field's length-warning colours (text tokens of another feature); a new asset
  pair (more palette for no gain); Idle as text only (loses the chip shape in dark) or `ChipFill` (still heavy).
- **Consequences:** amber and red match the rail's "needs you" and error families; in light mode Idle reads almost as
  text, and Working, Needs you and Error clearly outrank it.
