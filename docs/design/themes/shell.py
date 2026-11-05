"""Floating Glass shell tokens (brief 27 round 2, direction 1, piece 1): ShellBackground and PanelShadow, per theme.
Imported by themes.py.

- ShellBackground: the shell's flat colour, drawn instead of the vibrant material when Reduce Transparency is on. It is
  the effective (flattened) sidebar, WINDOW + MATERIAL + SidebarTint at TINT_OPACITY, so the flat fallback matches the
  glass it replaces and every sidebar text pair already measured on it holds.
- PanelShadow: the floating panels' shadow colour (non-text decoration; no contrast target), deeper in dark mode
  where a light shadow would not show.
- Pairs: text and the accent icon on the flat shell AND on the worst-case flattened material, i.e. the material over a
  white and over a black desktop instead of WINDOW (behind-window vibrancy shows the desktop through it).
"""
from wcag import flatten

SHADOW = {'light': '#000000@0.12', 'dark': '#000000@0.45'}
DESKTOPS = ('#FFFFFF', '#000000')


def solve_shell(m, t, sidebar):
    t['ShellBackground'] = sidebar(m, t)
    t['PanelShadow'] = SHADOW[m]


def worst_materials(m, t, material, tint_opacity):
    """The shell material flattened over each extreme desktop."""
    tint = t['SidebarTint'].split('@')[0] + '@%.2f' % tint_opacity
    return [(desk, flatten([desk, material[m], tint])) for desk in DESKTOPS]


def shell_pairs(t, m, txt, p, material, tint_opacity):
    surfaces = [('shell (flat)', t['ShellBackground'])]
    surfaces += [(f'shell material over {desk}', bg) for desk, bg in worst_materials(m, t, material, tint_opacity)]
    for name, bg in surfaces:
        p('text', f'Label on {name}', txt, t['Label'], [bg])
        p('text', f'Secondary on {name}', txt, t['SecondaryLabel'], [bg])
        p('text', f'AccentText on {name}', txt, t['AccentText'], [bg])
        p('nontext', f'Accent on {name}', 3, t['AccentColor'], [bg])
    p('separation', 'Panel (content) vs shell (flat)', 0, t['ContentBackground'], [t['ShellBackground']])
    p('separation', 'Panel (terminal) vs shell (flat)', 0, t['TerminalBackground'], [t['ShellBackground']])


def structure_fails(t, sidebar_effective):
    if t['ShellBackground'] != sidebar_effective:
        return ['ShellBackground is not the effective sidebar']
    return []
