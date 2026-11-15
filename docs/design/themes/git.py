"""Step 29 git tokens (docs/design/git/spec.md §9, §10; brief 29B round 1): the diff bands, the commit field and its
counters, per theme. Imported by themes.py. The rules are those of docs/design/git/tokens.py, which stays as the design
record; `check_design` proves the two agree.

Rules:
- DiffAddedBackground / DiffRemovedBackground: the shared status hues at the highest alpha <= the preferred one that keeps
  every editor text (Label, SecondaryLabel, every Syntax* role) at its target on the flattened band, band vs editor >= 1.06.
- DiffAddedEmphasis / DiffRemovedEmphasis: the same hue, solved against Label only (the text of an emphasis span is Label),
  emphasis vs band >= 1.10.
- DiffAddedText / DiffRemovedText: StatusAddedText / StatusDeletedText moved (lightness only) until they reach the target on
  the editor, the band and the emphasis.
- DiffGutterAdded / DiffGutterRemoved: the status hue moved until >= 3.0 on the editor (non-text).
- DiffHunkBackground = AccentSoft; DiffHunkText = AccentText moved until it reaches the target on the hunk band.
- Conflict rows (UX2-42): DiffConflictMarkerBackground / DiffConflictOursBackground / DiffConflictTheirsBackground are
  CONFLICT_HUE (orange, teal, purple: apart from the added green, the removed red and the hunk blue) solved like the
  Added band; DiffGutterConflictMarker / DiffGutterOurs / DiffGutterTheirs the same hue moved until >= 3.0 on the editor.
- CommitFieldBackground = CardBackground; CommitLengthWarn = SunText, CommitLengthOver = StatusDeletedText, both moved until
  they reach the target on the field.
"""
import json
import os
from wcag import cr, flatten
from surfaces import hls, from_hls, STEP, SYNTAX_ROLES, TEXT_MARGIN

DESIGN_TOKENS = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'git', 'tokens.json')
NON_TEXT = 3.0
SKELETON = 1.2  # The popup's loading bars (Separator) against the card: visible, decorative.
HUE = {'light': {'add': '#28CD41', 'del': '#FF3B30'}, 'dark': {'add': '#32D74B', 'del': '#FF453A'}}
PREFERRED = {'light': (0.16, 0.36), 'dark': (0.20, 0.42)}  # (band, emphasis) alphas, solved down
FLOOR = {'band': 1.06, 'emphasis': 1.10}  # band vs editor, emphasis vs band
ALPHA_STEP = 0.01
SIDES = (('add', 'Added', 'StatusAddedText'), ('del', 'Removed', 'StatusDeletedText'))
# A conflicted file's rows (UX2-42): the marker lines, our side (HEAD) and their side, each its own hue.
CONFLICT_HUE = {
    'light': {'ConflictMarker': '#FF9500', 'Ours': '#30B0C7', 'Theirs': '#AF52DE'},
    'dark': {'ConflictMarker': '#FF9F0A', 'Ours': '#40C8E0', 'Theirs': '#BF5AF2'},
}
CONFLICT_BANDS = (('ConflictMarker', 'conflict marker'), ('Ours', 'ours'), ('Theirs', 'theirs'))
WHITE = '#FFFFFF'
# Corrections to the solved values, applied by this file and by docs/design/git/tokens.py, so tokens.json carries them too.
# The solver measures on a backdrop rounded to 8 bits between layers, which is not the backdrop that is drawn:
# - High Contrast dark: DiffAddedText on the Added emphasis was 7.03 solved, but 6.98 as composited (GitContrastPairs,
#   unrounded), below 7.0. One alpha step of the emphasis gives 7.14; the emphasis stays 2.11 from the band.
# - High Contrast light: DiffRemovedText on the Removed emphasis was 7.03 solved, but 6.997 in themes.py, below 7.0. One 8-bit
#   step of the red gives 7.05, and the emphasis keeps its alpha.
DESIGN_CORRECTIONS = {
    ('contrast', 'dark'): {'DiffAddedEmphasis': '#32D74B@0.33'},
    ('contrast', 'light'): {'DiffRemovedText': '#66000A'},
}


def with_alpha(color, alpha):
    return color.split('@')[0] + '@%.2f' % alpha


def move(color, ok, lighter):
    h, l, s = hls(color)
    for _ in range(1000):
        c = from_hls(h, l, s)
        if ok(c):
            return c
        l += STEP if lighter else -STEP
    raise ValueError(f'git: {color} cannot reach its target')


def editor_texts(t):
    return [t['Label'], t['SecondaryLabel']] + [t['Syntax' + r] for r in SYNTAX_ROLES]


def solve_band(hue, preferred, base, floor, target, texts):
    """The highest alpha <= preferred keeping every text at `target` on base + hue@alpha, and the band >= floor vs base."""
    alpha = preferred
    while alpha > 0:
        band = flatten([base, with_alpha(hue, alpha)])
        if min(cr(c, band) for c in texts) >= target:
            if cr(band, base) < floor:
                raise ValueError(f'git: band alpha {alpha:.2f} too faint vs {base}')
            return with_alpha(hue, alpha), band
        alpha -= ALPHA_STEP
    raise ValueError('git: no band alpha')


def conflict_band(name):
    """DiffConflictMarkerBackground, DiffConflictOursBackground, DiffConflictTheirsBackground."""
    return 'DiffConflictMarkerBackground' if name == 'ConflictMarker' else f'DiffConflict{name}Background'


def solve_git(th, m, t):
    """Adds the 19 git tokens to `t` (after `_shared` and the editor tokens are set)."""
    dark = m == 'dark'; target = th.get('text', 4.5) + TEXT_MARGIN
    editor = t['ContentBackground']; shared = t['_shared']; card = t['CardBackground']; g = {}; bands = {}
    for key, name, _ in SIDES:
        hue = HUE[m][key]
        g[f'Diff{name}Background'], band = solve_band(
            hue, PREFERRED[m][0], editor, FLOOR['band'], target, editor_texts(t))
        g[f'Diff{name}Emphasis'], emphasis = solve_band(
            hue, PREFERRED[m][1], band, FLOOR['emphasis'], target, [t['Label']])
        bands[key] = (band, emphasis)
    for key, name, status in SIDES:
        surfaces = (editor,) + bands[key]
        g[f'Diff{name}Text'] = move(shared[status], lambda c: min(cr(c, s) for s in surfaces) >= target, dark)
        g[f'DiffGutter{name}'] = move(HUE[m][key], lambda c: cr(c, editor) >= NON_TEXT + TEXT_MARGIN, dark)
    for name, _ in CONFLICT_BANDS:
        hue = CONFLICT_HUE[m][name]
        g[conflict_band(name)], _ = solve_band(hue, PREFERRED[m][0], editor, FLOOR['band'], target, editor_texts(t))
        g[f'DiffGutter{name}'] = move(hue, lambda c: cr(c, editor) >= NON_TEXT + TEXT_MARGIN, dark)
    g['DiffHunkBackground'] = t['AccentSoft']
    hunk = flatten([editor, t['AccentSoft']])
    g['DiffHunkText'] = move(t['AccentText'], lambda c: cr(c, hunk) >= target, dark)
    g['CommitFieldBackground'] = card
    g['CommitLengthWarn'] = move(t['SunText'], lambda c: cr(c, card) >= target, dark)
    g['CommitLengthOver'] = move(shared['StatusDeletedText'], lambda c: cr(c, card) >= target, dark)
    g.update(DESIGN_CORRECTIONS.get((th['id'], m), {}))
    t.update(g)


def git_pairs(t, txt, p):
    """The git pairs of spec §10, recorded in themes.json (the Swift guard `GitContrastPairs` asserts the same list)."""
    editor = t['ContentBackground']; shared = t['_shared']
    for _, name, _status in SIDES:
        band = [editor, t[f'Diff{name}Background']]; emphasis = band + [t[f'Diff{name}Emphasis']]
        for role in ['Label', 'SecondaryLabel'] + ['Syntax' + r for r in SYNTAX_ROLES]:
            p('text', f'{role} on {name} band', txt, t[role], band)
        p('text', f'Label on {name} emphasis', txt, t['Label'], emphasis)
        p('text', f'Diff{name}Text on editor', txt, t[f'Diff{name}Text'], [editor])
        p('text', f'Diff{name}Text on {name} band', txt, t[f'Diff{name}Text'], band)
        p('text', f'Diff{name}Text on {name} emphasis', txt, t[f'Diff{name}Text'], emphasis)
        p('nontext', f'DiffGutter{name} on editor', NON_TEXT, t[f'DiffGutter{name}'], [editor])
    for name, label in CONFLICT_BANDS:
        band = [editor, t[conflict_band(name)]]
        for role in ['Label', 'SecondaryLabel'] + ['Syntax' + r for r in SYNTAX_ROLES]:
            p('text', f'{role} on {label} band', txt, t[role], band)
        p('nontext', f'DiffGutter{name} on editor', NON_TEXT, t[f'DiffGutter{name}'], [editor])
    hunk = [editor, t['DiffHunkBackground']]
    p('text', 'DiffHunkText on hunk header', txt, t['DiffHunkText'], hunk)
    p('text', 'SecondaryLabel on hunk header', txt, t['SecondaryLabel'], hunk)
    field = [t['CommitFieldBackground']]
    p('text', 'Label on commit field', txt, t['Label'], field)
    p('text', 'SecondaryLabel on commit field', txt, t['SecondaryLabel'], field)
    p('text', 'CommitLengthWarn on commit field', txt, t['CommitLengthWarn'], field)
    p('text', 'CommitLengthOver on commit field', txt, t['CommitLengthOver'], field)
    p('nontext', 'AccentColor focus ring on commit field', NON_TEXT, t['AccentColor'], field)
    error = [editor, shared['ErrorBannerBackground']]
    p('text', 'Label on error strip', txt, t['Label'], error)
    p('text', 'StatusDeletedText on error strip', txt, shared['StatusDeletedText'], error)
    p('text', 'White on StatusConflictedBadge', txt, WHITE, [shared['StatusConflictedBadge']])
    p('text', 'Label on NoticeBackground', txt, t['Label'], [editor, shared['NoticeBackground']])
    p('text', 'StatusAddedText on CardBackground', txt, shared['StatusAddedText'], [t['CardBackground']])
    p('skeleton', 'Separator skeleton bar on the popup card', SKELETON, t['Separator'], [editor])


def check_design(themes):
    """Every token must equal the design's `tokens.json`; returns one line per difference. `themes`: id -> theme."""
    with open(DESIGN_TOKENS, encoding='utf-8') as handle:
        design = json.load(handle)
    fails = []
    for tid, theme in design.items():
        for m in ('light', 'dark'):
            fails += [f"{theme['name']} {m}: {k} {themes[tid][m].get(k)} != design {v}"
                      for k, v in theme[m].items() if themes[tid][m].get(k) != v]
    return fails
