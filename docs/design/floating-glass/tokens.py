"""Floating Glass tokens (design lead, 2026-11-05). Derives the new surface tokens for all 6 themes from the committed
`docs/design/themes/themes.json`, measures every text/non-text pair with `docs/design/themes/wcag.py`, and writes
`tokens.json` (themes.json shape: {themeId: {light: {...}, dark: {...}}}) plus `contrast.md`.

Run from the repo root:  python3 -I docs/design/floating-glass/tokens.py
No network, no app. Rules are documented in spec.md §3 (materials) and §10 (tokens)."""
import json, os, sys
sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
THEMES = os.path.normpath(os.path.join(HERE, '..', 'themes'))
sys.path.insert(0, THEMES)
from wcag import cr, flatten, lum  # noqa: E402
from surfaces import hls, from_hls, STEP  # noqa: E402

SRC = json.load(open(os.path.join(THEMES, 'themes.json')))
# themes.py constants (sidebar material) — kept in sync by hand; the Lead's themes.py owns them.
WINDOW = {'light': '#ECECEC', 'dark': '#1E1E1E'}
MATERIAL = {'light': '#F2F1F4@0.9', 'dark': '#262628@0.9'}
TINT_OPACITY = 0.3
DESKTOPS = ('#FFFFFF', '#000000')
WHITE, BLACK = '#FFFFFF', '#000000'
CHIP_SEPARATION = 1.25  # dark chip vs tab band (surface vs surface, informational)

# Kite Sky's shell glow is the Round-2 mock value (passes AccentText 4.63 light); the others use their HeroTop.
GLOW_SKY = {'light': '#CFE4F8', 'dark': '#1B3A5C'}
ALPHA = {  # (light, dark) alphas; HC overrides below
    'PanelStroke': (0.10, 0.14), 'PanelShadow': (0.10, 0.50), 'ChipShadow': (0.12, 0.45),
    'OverlayShadow': (0.22, 0.65), 'HoverFill': (0.55, 0.05), 'PressedFill': (0.80, 0.09), 'Scrim': (0.20, 0.45),
}
HC_ALPHA = {'PanelStroke': (0.45, 0.45), 'PanelShadow': (0, 0), 'ChipShadow': (0, 0), 'OverlayShadow': (0, 0),
            'HoverFill': (0.12, 0.16), 'PressedFill': (0.18, 0.24), 'Scrim': (0.30, 0.60)}  # HC: ink plates, no glass


def a(color, alpha):
    return color.split('@')[0] + '@%.2f' % alpha


def derive(tid, m, t):
    hc = tid == 'contrast'; dark = m == 'dark'
    ink = t['Label'].split('@')[0]           # the theme's ink: shadows and fills in light are tinted ink, not black
    sep = t['Separator'].split('@')[0]
    al = HC_ALPHA if hc else ALPHA
    i = 1 if dark else 0
    out = {}
    out['ShellBackground'] = t['SidebarTint'] if hc else t['_sidebarEffective']
    out['ShellGlow'] = out['ShellBackground'] if hc else (GLOW_SKY[m] if tid == 'kiteSky' else t['HeroTop'])
    out['PanelStroke'] = a(sep, al['PanelStroke'][i])
    out['PanelShadow'] = a(BLACK if dark else ink, al['PanelShadow'][i])
    out['ChipShadow'] = a(BLACK if dark else ink, al['ChipShadow'][i])
    out['ChipHighlight'] = a(WHITE, 0 if hc else (0.07 if dark else 0.60))
    out['OverlayShadow'] = a(BLACK if dark else ink, al['OverlayShadow'][i])
    # Glass highlight plates: white in both modes (the glass "lights up"); High Contrast uses ink plates in light.
    out['HoverFill'] = a(ink if (hc and not dark) else WHITE, al['HoverFill'][i])
    out['PressedFill'] = a(ink if (hc and not dark) else WHITE, al['PressedFill'][i])
    out['Scrim'] = a(BLACK if dark else ink, al['Scrim'][i])
    # ChipFill: the raised chip. Light = the panel colour (white chip on the tinted band). Dark = the band lightened
    # (lightness only) until the chip is >= CHIP_SEPARATION from the tab band, so it reads as raised, not just outlined.
    if dark and not hc:
        h, l, s = hls(t['TabStripBackground'])
        while cr(from_hls(h, l, s), t['TabStripBackground']) < CHIP_SEPARATION:
            l += STEP
        out['ChipFill'] = from_hls(h, l, s)
    else:
        out['ChipFill'] = t['ContentBackground']
    return out


def worst_materials(m, t):
    tint = a(t['SidebarTint'], TINT_OPACITY)
    return [(d, flatten([d, MATERIAL[m], tint])) for d in DESKTOPS]


def pairs(tid, m, t, n):
    txt = 7.0 if tid == 'contrast' else 4.5
    P = []
    def p(group, name, thr, fg, layers): P.append((group, name, thr, round(cr(fg, layers), 2)))
    shell = n['ShellBackground']; glow = n['ShellGlow']
    surfaces = [('shell', [shell]), ('shell glow', [glow]), ('shell+hover', [shell, n['HoverFill']]),
                ('shell+pressed', [shell, n['PressedFill']]), ('glow+hover', [glow, n['HoverFill']])]
    if tid != 'contrast':
        surfaces += [(f'material over {d}', [bg]) for d, bg in worst_materials(m, t)]
    for nm, bg in surfaces:
        p('text', f'Label on {nm}', txt, t['Label'], bg)
        p('text', f'Secondary on {nm}', txt, t['SecondaryLabel'], bg)
        # Rule: AccentText never sits on a Hover/Pressed plate (its own hover is the AccentSoft chip), so those
        # combinations are informational (target 0).
        p('text', f'AccentText on {nm}', 0 if ('hover' in nm or 'pressed' in nm) else txt, t['AccentText'], bg)
        p('nontext', f'Accent on {nm}', 3.0, t['AccentColor'], bg)
    p('text', 'AccentText on branch chip (AccentSoft over shell)', txt, t['AccentText'], [shell, t['AccentSoft']])
    p('text', 'Label on chip (ChipFill)', txt, t['Label'], [n['ChipFill']])
    p('text', 'Secondary on chip (ChipFill)', txt, t['SecondaryLabel'], [n['ChipFill']])
    p('text', 'AccentText on chip (ChipFill)', txt, t['AccentText'], [n['ChipFill']])
    p('nontext', 'Accent on chip (ChipFill)', 3.0, t['AccentColor'], [n['ChipFill']])
    p('nontext', 'Claude badge on chip (ChipFill)', 3.0, t['ClaudeBadge'], [n['ChipFill']])
    p('text', 'Secondary on terminal panel', txt, t['SecondaryLabel'], [t['TerminalBackground']])
    p('text', 'Label on terminal panel', txt, t['Label'], [t['TerminalBackground']])
    p('text', 'Label on chip+hover', txt, t['Label'], [n['ChipFill'], n['HoverFill']])
    p('text', 'Secondary on chip+hover', txt, t['SecondaryLabel'], [n['ChipFill'], n['HoverFill']])
    p('text', 'Secondary on tab band (TabStripBackground)', txt, t['SecondaryLabel'], [t['TabStripBackground']])
    p('text', 'Secondary on tab band+hover', txt, t['SecondaryLabel'], [t['TabStripBackground'], n['HoverFill']])
    p('text', 'White on SelectionFill (selected row)', txt, WHITE, [t['SelectionFill']])
    p('text', 'Label on SelectionUnfocused', txt, t['Label'], [shell, t['SelectionUnfocused']])
    p('text', 'Label on card (CardBackground)', txt, t['Label'], [t['CardBackground']])
    p('text', 'Secondary on card (CardBackground)', txt, t['SecondaryLabel'], [t['CardBackground']])
    p('text', 'SunText on SunFill over shell', txt, t['SunText'], [shell, t['SunFill']])
    p('nontext', 'Accent focus ring on chip', 3.0, t['AccentColor'], [t['ContentBackground']])
    p('nontext', 'Accent focus ring on terminal panel', 3.0, t['AccentColor'], [t['TerminalBackground']])
    sh = t['_shared']
    p('nontext', 'Running dot on terminal panel', 3.0, sh['RunningIndicator'], [t['TerminalBackground']])
    p('nontext', 'Running dot on chip', 3.0, sh['RunningIndicator'], [n['ChipFill']])
    p('nontext', 'Claude badge on terminal panel', 3.0, t['ClaudeBadge'], [t['TerminalBackground']])
    p('nontext', 'Claude badge on shell', 3.0, t['ClaudeBadge'], [shell])
    p('nontext', 'Dirty dot (RailDirty) on tab band', 3.0, t['RailDirty'], [t['TabStripBackground']])
    p('separation', 'SelectionFill vs shell (pre-existing pair, informational)', 0, t['SelectionFill'], [shell])
    p('separation', 'Editor panel vs shell', 0, t['ContentBackground'], [shell])
    p('separation', 'Terminal panel vs shell', 0, t['TerminalBackground'], [shell])
    p('separation', 'Chip vs tab band', 0, n['ChipFill'], [t['TabStripBackground']])
    p('separation', 'Chip vs terminal panel', 0, n['ChipFill'], [t['TerminalBackground']])
    p('separation', 'Chip vs shell (nav chip)', 0, n['ChipFill'], [shell])
    p('separation', 'Hover plate vs shell', 0, flatten([shell, n['HoverFill']]), [shell])
    p('separation', 'Panel stroke vs shell', 0, flatten([shell, n['PanelStroke']]), [shell])
    return P


def main():
    out, md, fails = {}, [], []
    md.append('# Floating Glass — contrast (generated by tokens.py, WCAG 2.x via docs/design/themes/wcag.py)\n')
    md.append('Targets: text ≥ 4.5 (High Contrast ≥ 7.0), non-text ≥ 3.0. "separation" rows are informational (surface vs surface).\n')
    for tid, th in SRC.items():
        out[tid] = {'name': th['name']}
        for m in ('light', 'dark'):
            t = th[m]; n = derive(tid, m, t); out[tid][m] = n
            P = pairs(tid, m, t, n)
            md.append(f'\n## {th["name"]} — {m}\n')
            md.append('Tokens: ' + ', '.join(f'`{k}` {v}' for k, v in n.items()) + '\n')
            md.append('| Group | Pair | Target | Ratio |\n|---|---|---|---|')
            for g, nm, thr, v in P:
                flag = '' if (not thr or v >= thr) else ' **FAIL**'
                if flag: fails.append(f'{th["name"]} {m}: {nm} {v} < {thr}')
                md.append(f'| {g} | {nm} | {thr or "—"} | {v}{flag} |')
            mins = {}
            for g, nm, thr, v in P:
                if thr and (g not in mins or v < mins[g][1]): mins[g] = (nm, v)
            md.append('\nMinima: ' + '; '.join(f'{g} **{v}** ({nm})' for g, (nm, v) in mins.items()) + '\n')
    json.dump(out, open(os.path.join(HERE, 'tokens.json'), 'w'), indent=1)
    open(os.path.join(HERE, 'contrast.md'), 'w').write('\n'.join(md) + '\n')
    print('FAILS:', len(fails)); [print(' ', f) for f in fails]
    for tid, th in out.items():
        for m in ('light', 'dark'):
            print(f'{th["name"]:14s} {m:5s}', ' '.join(f'{k}={v}' for k, v in th[m].items()))


if __name__ == '__main__':
    main()
