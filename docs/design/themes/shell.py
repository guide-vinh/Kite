"""Floating Glass tokens (docs/design/floating-glass/spec.md §3, §10, §11; brief 27 round 2, piece A), per theme.
Imported by themes.py. A port of the rules of docs/design/floating-glass/tokens.py (the design lead's derivation):
the values match its tokens.json; the pairs are its contrast.md pairs, plus the shared M letter (spec §15 Q5).

Rules (light / dark; HC = High Contrast, theme id 'contrast'):
- ShellBackground = the effective sidebar (WINDOW + MATERIAL + SidebarTint at TINT_OPACITY): the flat fallback of the
  glass (Reduce Transparency, or the Transparency setting off). HC = SidebarTint (no material is ever created).
- ShellGlow = Kite Sky's mock values, the theme's HeroTop elsewhere; HC = ShellBackground (no glow).
- PanelStroke = the Separator base @0.10 / @0.14 (HC @0.45).
- PanelShadow / ChipShadow / OverlayShadow = the theme's ink (light) or black (dark) at 0.10/0.50, 0.12/0.45,
  0.22/0.65; HC all @0.
- ChipHighlight = white @0.60 / @0.07 (HC @0).
- HoverFill / PressedFill = white @0.55 / @0.05 and @0.80 / @0.09: the glass lights up. HC: ink plates in light
  (@0.12 / @0.18), white in dark (@0.16 / @0.24).
- Scrim = ink @0.20 / black @0.45 (HC @0.30 / @0.60).
- ChipFill = ContentBackground in light and HC; in dark the TabStripBackground lightened (lightness only) until
  chip vs band >= CHIP_SEPARATION.
- StatusModifiedText and the other bare status letters (shared, see `modified_letter_backdrops`, piece C): A M D R C T ?
  sit on the glass without a badge plate, every row state. The tree's code-file glyph tint (SyntaxString) is checked
  on the same surfaces (non-text).
"""
from wcag import cr, flatten
from surfaces import hls, from_hls, STEP

DESKTOPS = ('#FFFFFF', '#000000')
WHITE, BLACK = '#FFFFFF', '#000000'
HIGH_CONTRAST = 'contrast'
CHIP_SEPARATION = 1.25  # dark chip vs tab band (surface vs surface, informational)
GLOW_SKY = {'light': '#CFE4F8', 'dark': '#1B3A5C'}  # the Round-2 mock values (Kite Sky only)
ALPHA = {  # (light, dark)
    'PanelStroke': (0.10, 0.14), 'PanelShadow': (0.10, 0.50), 'ChipShadow': (0.12, 0.45),
    'OverlayShadow': (0.22, 0.65), 'HoverFill': (0.55, 0.05), 'PressedFill': (0.80, 0.09), 'Scrim': (0.20, 0.45),
}
HC_ALPHA = {'PanelStroke': (0.45, 0.45), 'PanelShadow': (0, 0), 'ChipShadow': (0, 0), 'OverlayShadow': (0, 0),
            'HoverFill': (0.12, 0.16), 'PressedFill': (0.18, 0.24), 'Scrim': (0.30, 0.60)}
LETTERS = ('StatusAddedText', 'StatusModifiedText', 'StatusDeletedText', 'StatusRenamedText', 'StatusCopiedText',
           'StatusTypeChangedText', 'StatusUntrackedText')
TOKENS = ('ShellBackground', 'ShellGlow', 'PanelStroke', 'PanelShadow', 'ChipShadow', 'ChipHighlight',
          'OverlayShadow', 'HoverFill', 'PressedFill', 'Scrim', 'ChipFill')


def a(color, alpha):
    return color.split('@')[0] + '@%.2f' % alpha


def base(color):
    return color.split('@')[0]


def plates(tid, m, ink):
    """HoverFill and PressedFill of a theme (only the theme's ink and its id matter)."""
    hc = tid == HIGH_CONTRAST; dark = m == 'dark'; i = 1 if dark else 0
    al = HC_ALPHA if hc else ALPHA
    plate = ink if (hc and not dark) else WHITE
    return a(plate, al['HoverFill'][i]), a(plate, al['PressedFill'][i])


def glow(tid, m, shell, hero_top):
    if tid == HIGH_CONTRAST:
        return shell
    return GLOW_SKY[m] if tid == 'kiteSky' else hero_top


def solve_shell(tid, m, t, sidebar):
    hc = tid == HIGH_CONTRAST; dark = m == 'dark'; i = 1 if dark else 0
    al = HC_ALPHA if hc else ALPHA
    ink = base(t['Label']); shade = BLACK if dark else ink
    t['ShellBackground'] = base(t['SidebarTint']) if hc else sidebar(m, t)
    t['ShellGlow'] = glow(tid, m, t['ShellBackground'], t['HeroTop'])
    t['PanelStroke'] = a(base(t['Separator']), al['PanelStroke'][i])
    for k in ('PanelShadow', 'ChipShadow', 'OverlayShadow', 'Scrim'):
        t[k] = a(shade, al[k][i])
    t['ChipHighlight'] = a(WHITE, 0 if hc else (0.07 if dark else 0.60))
    t['HoverFill'], t['PressedFill'] = plates(tid, m, ink)
    if dark and not hc:
        h, l, s = hls(t['TabStripBackground'])
        while cr(from_hls(h, l, s), t['TabStripBackground']) < CHIP_SEPARATION:
            l += STEP
        t['ChipFill'] = from_hls(h, l, s)
    else:
        t['ChipFill'] = t['ContentBackground']


def worst_materials(m, t, material, tint_opacity):
    """The shell material flattened over each extreme desktop (behind-window vibrancy shows the desktop)."""
    tint = a(t['SidebarTint'], tint_opacity)
    return [(desk, flatten([desk, material[m], tint])) for desk in DESKTOPS]


def glass_surfaces(tid, m, t, shell, glow_color, hover, pressed, material, tint_opacity):
    out = [('shell', [shell]), ('shell glow', [glow_color]), ('shell+hover', [shell, hover]),
           ('shell+pressed', [shell, pressed]), ('glow+hover', [glow_color, hover])]
    if tid != HIGH_CONTRAST:
        out += [(f'material over {d}', [bg]) for d, bg in worst_materials(m, t, material, tint_opacity)]
    return out


def modified_letter_backdrops(tid, m, t, sidebar, material, tint_opacity):
    """Every glass backdrop of the M letter for a theme spec `t` (raw spec values: SidebarTint, HeroTop, Label)."""
    shell = base(t['SidebarTint']) if tid == HIGH_CONTRAST else sidebar(m, t)
    hover, pressed = plates(tid, m, base(t['Label']))
    surfaces = glass_surfaces(tid, m, t, shell, glow(tid, m, shell, t['HeroTop']), hover, pressed, material,
                              tint_opacity)
    return [layers for _, layers in surfaces]


def shell_pairs(tid, t, m, txt, p, material, tint_opacity):
    """spec §11: every pair of tokens.py, then the shared M letter on each glass surface."""
    shell = t['ShellBackground']; chip = t['ChipFill']; sh = t['_shared']
    surfaces = glass_surfaces(tid, m, t, shell, t['ShellGlow'], t['HoverFill'], t['PressedFill'], material,
                              tint_opacity)
    for nm, bg in surfaces:
        p('text', f'Label on {nm}', txt, t['Label'], bg)
        p('text', f'Secondary on {nm}', txt, t['SecondaryLabel'], bg)
        # AccentText never sits on a hover/pressed plate (its own hover is the AccentSoft chip): informational.
        p('text', f'AccentText on {nm}', 0 if ('hover' in nm or 'pressed' in nm) else txt, t['AccentText'], bg)
        p('nontext', f'Accent on {nm}', 3, t['AccentColor'], bg)
        for letter in LETTERS:
            p('text', f'{letter} letter on {nm}', txt, sh[letter], bg)
        p('nontext', f'Code file tint (SyntaxString) on {nm}', 3, t['SyntaxString'], bg)
    p('text', 'AccentText on branch chip (AccentSoft over shell)', txt, t['AccentText'], [shell, t['AccentSoft']])
    for nm, key in (('Label', 'Label'), ('Secondary', 'SecondaryLabel'), ('AccentText', 'AccentText')):
        p('text', f'{nm} on chip (ChipFill)', txt, t[key], [chip])
    p('nontext', 'Accent on chip (ChipFill)', 3, t['AccentColor'], [chip])
    p('nontext', 'Claude badge on chip (ChipFill)', 3, t['ClaudeBadge'], [chip])
    p('nontext', 'Code file tint (SyntaxString) on chip (ChipFill)', 3, t['SyntaxString'], [chip])
    p('text', 'Label on terminal panel', txt, t['Label'], [t['TerminalBackground']])
    p('text', 'Label on chip+hover', txt, t['Label'], [chip, t['HoverFill']])
    p('text', 'Secondary on chip+hover', txt, t['SecondaryLabel'], [chip, t['HoverFill']])
    p('text', 'Secondary on tab band+hover', txt, t['SecondaryLabel'], [t['TabStripBackground'], t['HoverFill']])
    # On the terminal panel the pill's hover plate is one step down (HoverFill there measured 1.02:1, piece C).
    p('text', 'Secondary on terminal pill hover (TabStripBackground)', txt, t['SecondaryLabel'],
      [t['TerminalBackground'], t['TabStripBackground']])
    p('text', 'Label on SelectionUnfocused over shell', txt, t['Label'], [shell, t['SelectionUnfocused']])
    p('text', 'SunText on SunFill over shell', txt, t['SunText'], [shell, t['SunFill']])
    p('nontext', 'Accent focus ring on editor panel (ContentBackground)', 3, t['AccentColor'], [t['ContentBackground']])
    p('nontext', 'Accent focus ring on terminal panel', 3, t['AccentColor'], [t['TerminalBackground']])
    p('nontext', 'Running dot on terminal panel', 3, sh['RunningIndicator'], [t['TerminalBackground']])
    p('nontext', 'Running dot on chip', 3, sh['RunningIndicator'], [chip])
    p('nontext', 'Claude badge on terminal panel', 3, t['ClaudeBadge'], [t['TerminalBackground']])
    p('nontext', 'Claude badge on shell', 3, t['ClaudeBadge'], [shell])
    p('nontext', 'Dirty dot (RailDirty) on tab band', 3, t['RailDirty'], [t['TabStripBackground']])
    # Settings (piece E4): a segmented control's track is TabStripBackground over the CardBackground group box, and
    # the keyboard focus ring of the switch and the segmented control (2 pt AccentColor) sits on that box.
    p('text', 'Secondary on segmented track (TabStripBackground over card)', txt, t['SecondaryLabel'],
      [t['CardBackground'], t['TabStripBackground']])
    p('nontext', 'Accent focus ring on Settings group box (CardBackground)', 3, t['AccentColor'],
      [t['CardBackground']])
    # Round 3: Search Everywhere's selected scope (and the Find option toggles) is AccentText on AccentSoft over the
    # level-3 popup card (opaque ContentBackground).
    p('text', 'AccentText on AccentSoft over popup card (ContentBackground)', txt, t['AccentText'],
      [t['ContentBackground'], t['AccentSoft']])
    for nm, fg, bg in (('SelectionFill vs shell', t['SelectionFill'], shell),
                       ('Editor panel vs shell', t['ContentBackground'], shell),
                       ('Terminal panel vs shell', t['TerminalBackground'], shell),
                       ('Chip vs tab band', chip, t['TabStripBackground']),
                       ('Chip vs terminal panel', chip, t['TerminalBackground']),
                       ('Chip vs shell (nav chip)', chip, shell),
                       ('Hover plate vs shell', flatten([shell, t['HoverFill']]), shell),
                       ('Panel stroke vs shell', flatten([shell, t['PanelStroke']]), shell),
                       # Q4 (piece D): every dark theme and High Contrast edge the focused selection in PanelStroke.
                       ('SelectionFill+PanelStroke vs shell', flatten([t['SelectionFill'], t['PanelStroke']]), shell)):
        p('separation', nm, 0, fg, [bg])


def structure_fails(tid, t, sidebar_effective):
    out = [f'missing {k}' for k in TOKENS if k not in t]
    expected = base(t['SidebarTint']) if tid == HIGH_CONTRAST else sidebar_effective
    if t.get('ShellBackground') != expected:
        out.append('ShellBackground is not the effective sidebar (High Contrast: SidebarTint)')
    return out
