"""Project rail tokens (docs/design/project-rail/spec.md §1, brief 28): RailDirty, ClaudeBadge and the seven avatar
fills, and ClaudeSparkle, per theme. Imported by themes.py.

Rule (documented in docs/slp/reports/28-project-rail-a.md; Floating Glass piece C, brief 27):
- The rail sits on the glass (docs/design/floating-glass/spec.md §9) and has no fill of its own. Its plates are the
  glass plates of `shell.py`: the shell (and its glow at the top) at rest, HoverFill when hovered, PressedFill when
  pressed or current. The former RailBackground / RailHover / RailActive tokens are gone.
- RailDirty / ClaudeBadge seeds are the spec values in every theme (status colours, like RunningIndicator). Then
  lightness only (hue and saturation kept): each badge moves away from the rail surfaces until it reaches the non-text
  target on every one of them.
- ClaudeSparkle: the glyph in the Claude disc. White while white reaches the non-text target on the disc (the spec
  value), otherwise black: Kite Sky dark's disc must be light enough to stand off the glow + PressedFill plate, and
  white cannot reach 3:1 on such a disc (piece C).
- Avatar fills: the spec values (one value in light and dark) in every theme whose text target is 4.5. A theme with a
  stricter text target (High Contrast, 7:1) darkens each fill, lightness only (hue and saturation kept), until white
  initials reach that target; again one value for light and dark (brief 28 fix round 2, F2).
"""
from wcag import cr
from surfaces import hls, from_hls, STEP, TEXT_MARGIN

NON_TEXT = 3.0
BADGES = ('RailDirty', 'ClaudeBadge')
# Spec §1 / §2 (round 6 Kite Sky slots).
KITE_SKY_SPEC = {
    'light': dict(RailDirty='#B25E00', ClaudeBadge='#C15F3C'),
    'dark': dict(RailDirty='#E0A03A', ClaudeBadge='#D97757'),
}
# The avatar fills of the spec: the same in light and dark (white initials >= 4.5:1 on each); see `avatars`.
AVATARS = {
    'RailAvatarSky': '#1872CC', 'RailAvatarFern': '#1F7A4B', 'RailAvatarPaper': '#A8521F',
    'RailAvatarDusk': '#B0386A', 'RailAvatarViolet': '#6B4FBB', 'RailAvatarTeal': '#0F7280',
    'RailAvatarGraphite': '#5A5F6B',
}
WHITE = '#FFFFFF'
BLACK = '#000000'


def surfaces(t):
    """The rail's backdrops on the glass (needs the tokens of `shell.solve_shell`): the rest, hover and pressed /
    current plates, on the plain shell and under the glow at the top."""
    out = []
    for nm, base in (('shell', t['ShellBackground']), ('glow', t['ShellGlow'])):
        out += [(nm, [base]), (f'{nm}+hover', [base, t['HoverFill']]), (f'{nm}+pressed', [base, t['PressedFill']])]
    return out


def avatars(th):
    """The avatar fills of theme `th`: the spec values, darkened for a text target above 4.5 (same in both modes)."""
    target = th.get('text', 4.5)
    if target <= 4.5:
        return dict(AVATARS)
    return {k: move(v, lambda c: cr(WHITE, c) >= target + TEXT_MARGIN, False) for k, v in AVATARS.items()}


def move(color, ok, lighter):
    h, l, s = hls(color)
    for _ in range(1000):
        c = from_hls(h, l, s)
        if ok(c):
            return c
        l += STEP if lighter else -STEP
    raise ValueError(f'rail: {color} cannot reach its targets')


def solve_rail(th, m, t):
    """Adds the rail tokens to `t` (after `_shared` and the glass tokens of `shell.solve_shell` are set)."""
    dark = m == 'dark'; nt = NON_TEXT + TEXT_MARGIN
    backdrops = [layers for _, layers in surfaces(t)]
    r = {k: KITE_SKY_SPEC[m][k] for k in BADGES}
    for b in BADGES:  # Away from the rail surfaces: darker in light, lighter in dark.
        r[b] = move(r[b], lambda c: min(cr(c, bg) for bg in backdrops) >= nt, dark)
    r['ClaudeSparkle'] = WHITE if cr(WHITE, r['ClaudeBadge']) >= nt else BLACK
    r.update(avatars(th))
    t.update(r)


def rail_pairs(t, txt, p):
    """The rail pairs on the glass plates, recorded in themes.json (the Swift guard asserts the same list)."""
    for nm, bg in surfaces(t):
        p('text', f'Label on rail {nm}', txt, t['Label'], bg)
        # On the pressed / current plate an expanded row's second line is drawn in Label (Secondary on Kite Sky's dark
        # glow + PressedFill is 4.08), so Secondary is measured on the rest and hover plates only.
        if 'pressed' not in nm:
            p('text', f'Secondary on rail {nm}', txt, t['SecondaryLabel'], bg)
        p('nontext', f'Accent bar on rail {nm}', NON_TEXT, t['AccentColor'], bg)
        p('nontext', f'Running dot on rail {nm}', NON_TEXT, t['_shared']['RunningIndicator'], bg)
        for b in BADGES:
            p('nontext', f'{b} on rail {nm}', NON_TEXT, t[b], bg)
    p('nontext', 'Sparkle (ClaudeSparkle) on the Claude disc', NON_TEXT, t['ClaudeSparkle'], [t['ClaudeBadge']])
    for name in AVATARS:
        p('avatar', f'White initials on {name}', txt, WHITE, [t[name]])
