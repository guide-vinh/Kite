"""Project rail tokens (docs/design/project-rail/spec.md §1, brief 28): RailBackground, RailHover, RailActive, RailDirty,
ClaudeBadge and the seven avatar fills, per theme. Imported by themes.py.

Rule (documented in docs/slp/reports/28-project-rail-a.md):
- Kite Sky seeds are the spec values. Every other theme's seeds keep Kite Sky's *lightness step* from the effective
  (flattened) sidebar: RailBackground / RailHover take the hue and saturation of the theme's SidebarTint, RailActive
  the hue of the theme's AccentColor with the spec plate's saturation. RailDirty / ClaudeBadge seeds are the spec
  values in every theme (status colours, like RunningIndicator).
- Then lightness only (hue and saturation kept): the two badges move away from the plates until each reaches the
  non-text target on every plate seed; the plates move away from the glyphs on them (lighter in light, darker in dark)
  until SecondaryLabel reaches the text target and the accent bar, RunningIndicator and both badges reach 3:1.
- Avatar fills: the spec values (one value in light and dark) in every theme whose text target is 4.5. A theme with a
  stricter text target (High Contrast, 7:1) darkens each fill, lightness only (hue and saturation kept), until white
  initials reach that target; again one value for light and dark (brief 28 fix round 2, F2).
"""
from wcag import cr, lum
from surfaces import hls, from_hls, STEP, TEXT_MARGIN

NON_TEXT = 3.0
PLATES = ('RailBackground', 'RailHover', 'RailActive')
BADGES = ('RailDirty', 'ClaudeBadge')
# Spec §1 / §2 (round 6 Kite Sky slots).
KITE_SKY_SPEC = {
    'light': dict(RailBackground='#E1E1E7', RailHover='#D1D1D8', RailActive='#D2DCEB',
                  RailDirty='#B25E00', ClaudeBadge='#C15F3C'),
    'dark': dict(RailBackground='#232327', RailHover='#313137', RailActive='#29364A',
                 RailDirty='#E0A03A', ClaudeBadge='#D97757'),
}
# Kite Sky's effective sidebar the spec steps are measured from (themes.json `_sidebarEffective`).
KITE_SKY_SIDEBAR = {'light': '#EEF1F5', 'dark': '#20252B'}
# The avatar fills of the spec: the same in light and dark (white initials >= 4.5:1 on each); see `avatars`.
AVATARS = {
    'RailAvatarSky': '#1872CC', 'RailAvatarFern': '#1F7A4B', 'RailAvatarPaper': '#A8521F',
    'RailAvatarDusk': '#B0386A', 'RailAvatarViolet': '#6B4FBB', 'RailAvatarTeal': '#0F7280',
    'RailAvatarGraphite': '#5A5F6B',
}
WHITE = '#FFFFFF'


def step(token, m):
    """Kite Sky's lightness step of `token` from its effective sidebar."""
    return hls(KITE_SKY_SPEC[m][token])[1] - hls(KITE_SKY_SIDEBAR[m])[1]


def seeds(th, m, t, sidebar):
    if th['id'] == 'kiteSky':
        return dict(KITE_SKY_SPEC[m])
    base = hls(sidebar)[1]
    th_h, _, th_s = hls(t['SidebarTint'].split('@')[0])
    ac_h = hls(t['AccentColor'].split('@')[0])[0]
    active_s = hls(KITE_SKY_SPEC[m]['RailActive'])[2]
    out = {k: from_hls(th_h, base + step(k, m), th_s) for k in ('RailBackground', 'RailHover')}
    out['RailActive'] = from_hls(ac_h, base + step('RailActive', m), active_s)
    out.update({k: KITE_SKY_SPEC[m][k] for k in BADGES})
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


def solve_rail(th, m, t, sidebar_of):
    """Adds the rail tokens to `t` (after `_shared` is set: RunningIndicator is drawn on the plates)."""
    dark = m == 'dark'; txt = th.get('text', 4.5) + TEXT_MARGIN; nt = NON_TEXT + TEXT_MARGIN
    r = seeds(th, m, t, sidebar_of(m, t))
    for b in BADGES:  # Away from the plates: darker in light, lighter in dark.
        r[b] = move(r[b], lambda c: min(cr(c, r[p]) for p in PLATES) >= nt, dark)
    glyphs = [t['AccentColor'], t['_shared']['RunningIndicator']] + [r[b] for b in BADGES]
    for p in PLATES:  # Away from the glyphs: lighter in light, darker in dark.
        ok = lambda c: cr(t['SecondaryLabel'], c) >= txt and min(cr(g, c) for g in glyphs) >= nt
        r[p] = move(r[p], ok, not dark)
    r.update(avatars(th))
    t.update(r)


def rail_pairs(t, txt, p):
    """The rail pairs of spec §5, recorded in themes.json (the Swift guard asserts the same list)."""
    for plate in PLATES:
        bg = t[plate]
        p('text', f'Secondary on {plate}', txt, t['SecondaryLabel'], [bg])
        p('nontext', f'Accent bar on {plate}', NON_TEXT, t['AccentColor'], [bg])
        p('nontext', f'Running dot on {plate}', NON_TEXT, t['_shared']['RunningIndicator'], [bg])
        for b in BADGES:
            p('nontext', f'{b} on {plate}', NON_TEXT, t[b], [bg])
    for name in AVATARS:
        p('avatar', f'White initials on {name}', txt, WHITE, [t[name]])


def structure_fails(t, m):
    """The hover plate stays darker than the rail in light and lighter in dark (it must read as a plate)."""
    dark = m == 'dark'
    if (lum(t['RailHover']) > lum(t['RailBackground'])) != dark:
        return ['rail: hover plate on the wrong side of the rail']
    return []
