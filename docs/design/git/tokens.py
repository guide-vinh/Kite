"""Step 29 git tokens (design lead, 2026-11-06): diff backgrounds and the commit area, derived per theme from the committed
`docs/design/themes/themes.json`, measured with `docs/design/themes/wcag.py`, written to `tokens.json` (themes.json shape)
and `contrast.md`. Same pattern as `docs/design/floating-glass/tokens.py`; the Lead ports the rules into
`docs/design/themes/` (e.g. `git.py`, imported by `themes.py` like `shell.py`) so `make themes` generates the colorsets.

Run from the repo root:  python3 -I docs/design/git/tokens.py

Rules (spec.md §9):
- DiffAddedBackground / DiffRemovedBackground: the shared status hues (green 28CD41 / 32D74B, red FF3B30 / FF453A) at a
  low alpha over ContentBackground; the alpha is solved DOWN from the preferred value until every editor text colour
  (Label, SecondaryLabel line numbers, every Syntax* role) keeps >= 4.5 (High Contrast 7.0) on the flattened band, and
  never below the floor so the band stays visible (band vs editor >= 1.08).
- DiffAddedEmphasis / DiffRemovedEmphasis: the same hue at a higher alpha (word-level changes inside a line); solved the
  same way against Label only (an emphasis span draws its text in Label or Diff*Text, never in a syntax colour; line
  numbers never sit on it), floor >= 1.10 vs the band.
- DiffAddedText / DiffRemovedText: the shared StatusAddedText / StatusDeletedText, moved (lightness only) until >= 4.5
  (HC 7.0) on the editor, on the band and on the emphasis.
- DiffHunkBackground: AccentSoft over the editor (already measured for the current-line band); DiffHunkText: AccentText,
  moved until >= 4.5 on it.
- DiffGutterAdded / DiffGutterRemoved: the status hue as a 3 pt gutter bar: non-text >= 3.0 on ContentBackground.
- CommitFieldBackground: the commit message field, = CardBackground on the glass (already measured); CommitLengthWarn =
  SunText (summary > 50), CommitLengthOver = StatusDeletedText (summary > 72): text on CardBackground >= 4.5 / 7.0.

`DESIGN_CORRECTIONS` (`docs/design/themes/git.py`, with their reasons) override two High Contrast values after the solve, so
a re-run keeps them. Pairs are compared unrounded; only the printed ratio has two decimals.
"""
import json, os, sys
sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
THEMES = os.path.normpath(os.path.join(HERE, '..', 'themes'))
sys.path.insert(0, THEMES)
from wcag import cr, flatten  # noqa: E402
from surfaces import hls, from_hls, STEP, SYNTAX_ROLES  # noqa: E402
from git import DESIGN_CORRECTIONS  # noqa: E402

SRC = json.load(open(os.path.join(THEMES, 'themes.json')))
HUE = {'light': {'add': '#28CD41', 'del': '#FF3B30'}, 'dark': {'add': '#32D74B', 'del': '#FF453A'}}
PREFERRED = {'light': (0.16, 0.36), 'dark': (0.20, 0.42)}   # (band, emphasis) alphas, solved down
FLOOR = {'band': 1.06, 'emphasis': 1.10}                      # band vs editor, emphasis vs band (surface separations)
ALPHA_STEP = 0.01
TEXT_MARGIN = 0.03
GUTTER_TARGET = 3.0 + TEXT_MARGIN


def a(color, alpha):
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


def solve_band(t, m, hue, preferred, base, floor, txt, texts=None):
    """Highest alpha <= preferred keeping every editor text at `txt` on base+hue@alpha and the band >= floor vs base."""
    alpha = preferred
    while alpha > 0:
        band = flatten([base, a(hue, alpha)])
        if min(cr(c, band) for c in (texts or editor_texts(t))) >= txt:
            if cr(band, base) < floor:
                raise ValueError(f'git: band alpha {alpha:.2f} too faint vs {base}')
            return a(hue, alpha), band
        alpha -= ALPHA_STEP
    raise ValueError('git: no band alpha')


def derive(tid, m, t):
    hc = tid == 'contrast'; dark = m == 'dark'
    txt = (7.0 if hc else 4.5) + TEXT_MARGIN
    ed = t['ContentBackground']; out = {}
    bands = {}
    for key, name in (('add', 'Added'), ('del', 'Removed')):
        hue = HUE[m][key]
        tok, band = solve_band(t, m, hue, PREFERRED[m][0], ed, FLOOR['band'], txt)
        out[f'Diff{name}Background'] = tok; bands[key] = band
        # Emphasis spans draw their text in Label / Diff*Text only (no syntax colouring inside a changed word).
        emp_tok, emp = solve_band(t, m, hue, PREFERRED[m][1], band, FLOOR['emphasis'], txt, [t['Label']])
        out[f'Diff{name}Emphasis'] = emp_tok; bands[key + 'E'] = emp
    sh = t['_shared']
    for key, name, src in (('add', 'Added', sh['StatusAddedText']), ('del', 'Removed', sh['StatusDeletedText'])):
        ok = lambda c, k=key: min(cr(c, ed), cr(c, bands[k]), cr(c, bands[k + 'E'])) >= txt
        out[f'Diff{name}Text'] = move(src, ok, dark)
        out[f'DiffGutter{name}'] = move(HUE[m][key], lambda c: cr(c, ed) >= GUTTER_TARGET, dark)
    out['DiffHunkBackground'] = t['AccentSoft']
    hunk = flatten([ed, t['AccentSoft']])
    out['DiffHunkText'] = move(t['AccentText'], lambda c: cr(c, hunk) >= txt, dark)
    out['CommitFieldBackground'] = t['CardBackground']
    out['CommitLengthWarn'] = move(t['SunText'], lambda c: cr(c, t['CardBackground']) >= txt, dark)
    out['CommitLengthOver'] = move(sh['StatusDeletedText'], lambda c: cr(c, t['CardBackground']) >= txt, dark)
    out.update(DESIGN_CORRECTIONS.get((tid, m), {}))
    return out, bands


def pairs(tid, m, t, n, bands):
    txt = 7.0 if tid == 'contrast' else 4.5
    ed = t['ContentBackground']; P = []
    def p(g, nm, thr, fg, layers): P.append((g, nm, thr, cr(fg, layers)))
    for key, name in (('add', 'Added'), ('del', 'Removed')):
        band = [ed, n[f'Diff{name}Background']]; emp = band + [n[f'Diff{name}Emphasis']]
        for role in ['Label', 'SecondaryLabel'] + ['Syntax' + r for r in SYNTAX_ROLES]:
            p('text', f'{role} on {name} band', txt, t[role], band)
        p('text', f'Label on {name} emphasis', txt, t['Label'], emp)
        p('text', f'Diff{name}Text on editor', txt, n[f'Diff{name}Text'], [ed])
        p('text', f'Diff{name}Text on {name} band', txt, n[f'Diff{name}Text'], band)
        p('text', f'Diff{name}Text (+/- sign) on {name} emphasis', txt, n[f'Diff{name}Text'], emp)
        p('nontext', f'DiffGutter{name} on editor', 3.0, n[f'DiffGutter{name}'], [ed])
        p('separation', f'{name} band vs editor', 0, flatten(band), [ed])
        p('separation', f'{name} emphasis vs band', 0, flatten(emp), band)
    hunk = [ed, n['DiffHunkBackground']]
    p('text', 'DiffHunkText on hunk header', txt, n['DiffHunkText'], hunk)
    p('text', 'SecondaryLabel on hunk header', txt, t['SecondaryLabel'], hunk)
    cf = [n['CommitFieldBackground']]
    p('text', 'Label on commit field', txt, t['Label'], cf)
    p('text', 'SecondaryLabel (placeholder, counter) on commit field', txt, t['SecondaryLabel'], cf)
    p('text', 'CommitLengthWarn on commit field', txt, n['CommitLengthWarn'], cf)
    p('text', 'CommitLengthOver on commit field', txt, n['CommitLengthOver'], cf)
    p('nontext', 'AccentColor focus ring on commit field', 3.0, t['AccentColor'], cf)
    sh = t['_shared']
    p('text', 'Label on error card banner (ErrorBannerBackground over ContentBackground)', txt, t['Label'], [ed, sh['ErrorBannerBackground']])
    p('text', 'StatusDeletedText on error banner', txt, sh['StatusDeletedText'], [ed, sh['ErrorBannerBackground']])
    p('text', 'White on StatusConflictedBadge', txt, '#FFFFFF', [sh['StatusConflictedBadge']])
    p('text', 'Label on NoticeBackground over ContentBackground (hook output)', txt, t['Label'], [ed, sh['NoticeBackground']])
    p('text', 'StatusAddedText on CardBackground (commit success)', txt, sh['StatusAddedText'], [t['CardBackground']])
    return P


def main():
    out, md, fails = {}, [], []
    md.append('# Step 29 git tokens — contrast (generated by tokens.py, WCAG 2.x via docs/design/themes/wcag.py)\n')
    md.append('Targets: text ≥ 4.5 (High Contrast ≥ 7.0), non-text ≥ 3.0; "separation" rows are informational.\n')
    for tid, th in SRC.items():
        out[tid] = {'name': th['name']}
        for m in ('light', 'dark'):
            t = th[m]; n, bands = derive(tid, m, t); out[tid][m] = n
            P = pairs(tid, m, t, n, bands)
            md.append(f'\n## {th["name"]} — {m}\n')
            md.append('Tokens: ' + ', '.join(f'`{k}` {v}' for k, v in n.items()) + '\n')
            md.append('| Group | Pair | Target | Ratio |\n|---|---|---|---|')
            for g, nm, thr, v in P:
                flag = '' if (not thr or v >= thr) else ' **FAIL**'
                if flag: fails.append(f'{th["name"]} {m}: {nm} {v:.3f} < {thr}')
                md.append(f'| {g} | {nm} | {thr or "—"} | {round(v, 2)}{flag} |')
            mins = {}
            for g, nm, thr, v in P:
                if thr and (g not in mins or v < mins[g][1]): mins[g] = (nm, v)
            md.append('\nMinima: ' + '; '.join(f'{g} **{round(v, 2)}** ({nm})' for g, (nm, v) in mins.items()) + '\n')
    json.dump(out, open(os.path.join(HERE, 'tokens.json'), 'w'), indent=1)
    open(os.path.join(HERE, 'contrast.md'), 'w').write('\n'.join(md) + '\n')
    print('FAILS:', len(fails)); [print(' ', f) for f in fails]
    for tid, th in out.items():
        for m in ('light', 'dark'):
            print(f'{th["name"]:14s} {m:5s}', ' '.join(f'{k}={v}' for k, v in th[m].items()))


if __name__ == '__main__':
    main()
