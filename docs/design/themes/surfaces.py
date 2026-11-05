"""Round 6 (direction A "Native Pro", ADR 0029): surface hierarchy, editor syntax tokens and EditorSelection.
Imported by themes.py. Every solve moves lightness only (hue and saturation kept), like the r6 `tune()`."""
import colorsys
from wcag import rgb, hx, cr, flatten, lum

# Required contrast ratio between two surfaces (a separation, not text). High Contrast keeps terminal = content.
SEP_TABS, SEP_SIDEBAR, SEP_TERMINAL = 1.06, 1.04, 1.03
# Solve a little past each separation so the Swift guard (real windowBackgroundColor under the sidebar) holds.
SEP_MARGIN = 0.01
# Hairline alpha of direction A (ink@0.12 light / white@0.10 dark); High Contrast keeps its crisp 0.45.
SEPARATOR_ALPHA = {'light': 0.12, 'dark': 0.10}
# Temperature rule: a surface (or the comment colour) with chroma >= TEMP_CHROMA has a hue within TEMP_HUE of the tint.
TEMP_CHROMA, TEMP_HUE = 4, 30
TEMP_TOKENS = ['ContentBackground', 'CardBackground', 'TabStripBackground', 'TerminalBackground', 'SidebarTint',
               'HeroTop', 'HeroBottom', 'SyntaxComment']
SYNTAX_ROLES = ['Keyword', 'String', 'Type', 'Function', 'Number', 'Comment']
# Direction A syntax, as solved in docs/slp/reviews/design-ui-r6.md (the seeds of every theme).
SYNTAX_A = {
    'light': dict(Keyword='#9B2393', String='#C41A16', Type='#0B4F79', Function='#326D74', Number='#1C00CF',
                  Comment='#5D6C79'),
    'dark': dict(Keyword='#FF7AB2', String='#FF8170', Type='#5DD8FF', Function='#78C2B3', Number='#D9C97C',
                 Comment='#8E9AA4'),
}
# EditorSelection = the theme accent at the highest alpha (from PREFERRED down, step SELECTION_STEP) that keeps every
# editor text colour (with the comment already muted from Label) at its target; always above the current-line band's
# alpha by at least SELECTION_GAP so a selection reads stronger than the band. No such alpha -> the solve fails.
SELECTION_PREFERRED = {'light': 0.24, 'dark': 0.32}
SELECTION_STEP, SELECTION_GAP = 0.01, 0.01
INSERTION_POINT = 3.0
# Comments read as muted next to code: luminance ratio comment vs Label (EditorPaletteTests.minimumCommentSeparation).
COMMENT_SEPARATION = 2.0
STEP = 0.002
# Solve text past its target: wcag.py rounds every flattened layer to 8 bits, the Swift guard does not (≈ 0.02).
TEXT_MARGIN = 0.03


def hls(c):
    return colorsys.rgb_to_hls(*rgb(c)[0])


def from_hls(h, l, s):
    return hx(colorsys.hls_to_rgb(h, max(0.0, min(1.0, l)), s))


def chroma(c):
    v = [round(x * 255) for x in rgb(c)[0]]
    return max(v) - min(v)


def hue(c):
    return colorsys.rgb_to_hsv(*rgb(c)[0])[0] * 360


def hue_distance(a, b):
    d = abs(a - b) % 360
    return min(d, 360 - d)


def tune(color, bgs, target, dark):
    """Move lightness (keep hue/sat) until `color` reaches `target` on every layer list in `bgs` (no-op if it does)."""
    h, l, s = hls(color)
    for _ in range(1000):
        c = from_hls(h, l, s)
        if min(cr(c, b) for b in bgs) >= target:
            return c
        l += STEP if dark else -STEP
    raise ValueError(f'tune: {color} cannot reach {target}')


def separate(color, ref, target, darker, effective=lambda c: c):
    """Move `color`'s lightness until effective(color) is on the `darker` side of `ref` by >= target."""
    h, l, s = hls(color.split('@')[0])
    for _ in range(1000):
        c = from_hls(h, l, s); e = effective(c)
        if cr(e, ref) >= target and (lum(e) < lum(ref)) == darker:
            return c
        l += -STEP if darker else STEP
    raise ValueError(f'separate: {color} cannot reach {target} vs {ref}')


def with_alpha(c, a):
    return c.split('@')[0] + '@%.2f' % a


def alpha_of(c):
    return rgb(c)[1]


def solve_surfaces(th, m, t, sidebar_of):
    """Direction A surface hierarchy (lightness only): tab strip, sidebar tint and terminal one step off content."""
    content = t['ContentBackground']; dark = m == 'dark'; hc = th['id'] == 'contrast'
    # Tab strip / title row: darker than content in light, lighter in dark.
    t['TabStripBackground'] = separate(t['TabStripBackground'], content, SEP_TABS + SEP_MARGIN, not dark)
    # Sidebar: keep the side it is on, move the tint away from content until the flattened sidebar separates.
    side_darker = lum(sidebar_of(m, t)) < lum(content)
    tint_eff = lambda c: sidebar_of(m, dict(t, SidebarTint=c))
    t['SidebarTint'] = separate(t['SidebarTint'], content, SEP_SIDEBAR + SEP_MARGIN, side_darker, tint_eff)
    if not hc:  # Terminal: one quieter step darker than the editor in both modes.
        t['TerminalBackground'] = separate(t['TerminalBackground'], content, SEP_TERMINAL + SEP_MARGIN, True)
        t['Separator'] = with_alpha(t['Separator'], SEPARATOR_ALPHA[m])


def comment_seed(m, tint):
    """A's comment saturation/lightness with the theme tint's hue. A near-neutral tint (chroma below TEMP_CHROMA)
    has no meaningful hue: it keeps A's comment unchanged (its own cool hue); a tint with no hue at all -> neutral."""
    h, l, s = hls(SYNTAX_A[m]['Comment'])
    if chroma(tint) == 0:
        return from_hls(h, l, 0.0)
    if chroma(tint) < TEMP_CHROMA:
        return SYNTAX_A[m]['Comment']
    return from_hls(hue(tint) / 360, l, s)


def on_grid(c):
    """`c` with its alpha on the 8-bit grid the asset catalog stores (scripts/generate-theme-assets.py)."""
    hex_part, _, a = c.partition('@')
    return hex_part + '@%.6f' % (round(float(a) * 255) / 255) if a else c


def editor_surfaces(t):
    content = t['ContentBackground']
    return [[content], [content, on_grid(t['AccentSoft'])], [content, on_grid(t['EditorSelection'])]]


def solve_editor(th, m, t):
    """Syntax* tokens and EditorSelection for the editor (ContentBackground surface, ADR 0029)."""
    dark = m == 'dark'; txt = th.get('text', 4.5); content = t['ContentBackground']
    cur = [content, on_grid(t['AccentSoft'])]
    seeds = dict(SYNTAX_A[m]); seeds['Comment'] = comment_seed(m, t['SidebarTint'])
    syn = {r: tune(c, [[content], cur], txt + TEXT_MARGIN, dark) for r, c in seeds.items()}
    syn['Comment'] = mute_comment(syn['Comment'], t['Label'], dark)
    # Colours that cannot move far: Label, SecondaryLabel, and the comment at its most readable while still muted.
    texts = [t['Label'], t['SecondaryLabel'], comment_limit(syn['Comment'], t['Label'], dark)]
    floor = alpha_of(t['AccentSoft']) + SELECTION_GAP; a = SELECTION_PREFERRED[m]
    passes = lambda a: min(cr(c, [content, on_grid(with_alpha(t['AccentColor'], a))]) for c in texts) >= txt + TEXT_MARGIN
    while not passes(a):
        a = round(a - SELECTION_STEP, 2)
        if a < floor - 1e-9:
            raise ValueError(f"{th['id']} {m}: no EditorSelection alpha above the current-line band keeps the text")
    t['EditorSelection'] = with_alpha(t['AccentColor'], a)
    for r in SYNTAX_ROLES:
        t['Syntax' + r] = tune(syn[r], editor_surfaces(t), txt + TEXT_MARGIN, dark)
    if cr(t['SyntaxComment'], t['Label']) < COMMENT_SEPARATION:
        raise ValueError(f"{m}: comment {t['SyntaxComment']} cannot be both muted and readable on the selection")


def comment_limit(color, label, dark):
    """The comment moved toward Label as far as it stays >= COMMENT_SEPARATION from it (most contrast on surfaces)."""
    h, l, s = hls(color)
    while cr(from_hls(h, l + (STEP if dark else -STEP), s), label) >= COMMENT_SEPARATION + 0.01:
        l += STEP if dark else -STEP
    return from_hls(h, l, s)


def mute_comment(color, label, dark):
    """Move the comment toward the surface until it is >= COMMENT_SEPARATION from Label (no-op if it is)."""
    h, l, s = hls(color)
    for _ in range(1000):
        c = from_hls(h, l, s)
        if cr(c, label) >= COMMENT_SEPARATION + 0.01:
            return c
        l += -STEP if dark else STEP
    raise ValueError('mute_comment: no solution')


def editor_pairs(t, txt, p):
    """Editor text on the editor, the current-line band and the selection; insertion point; separations."""
    content = t['ContentBackground']
    for nm, layers in zip(('editor', 'current line', 'selection'), editor_surfaces(t)):
        for r in SYNTAX_ROLES:
            p('syntax', f'Syntax{r} on {nm}', txt, t['Syntax' + r], layers)
        p('editor', f'Label on {nm}', txt, t['Label'], layers)
        p('editor', f'Secondary (line numbers) on {nm}', txt, t['SecondaryLabel'], layers)
    p('muted', 'Comment vs Label (muted)', COMMENT_SEPARATION, t['SyntaxComment'], [t['Label']])
    p('nontext', 'Insertion point on editor', INSERTION_POINT, t['AccentColor'], [content])
    p('nontext', 'Insertion point on current line', INSERTION_POINT, t['AccentColor'], [content, t['AccentSoft']])


def separation_pairs(th, t, sb, p):
    content = t['ContentBackground']
    p('separation', 'Tab strip vs content', SEP_TABS, t['TabStripBackground'], [content])
    p('separation', 'Effective sidebar vs content', SEP_SIDEBAR, sb, [content])
    if th['id'] != 'contrast':
        p('separation', 'Terminal vs content', SEP_TERMINAL, t['TerminalBackground'], [content])


def structure_fails(th, m, t):
    """Ordering (tab strip darker in light / lighter in dark; terminal darker) and the temperature rule."""
    fails = []; content = t['ContentBackground']; dark = m == 'dark'
    if (lum(t['TabStripBackground']) > lum(content)) != dark:
        fails.append('tab strip on the wrong side of content')
    if th['id'] != 'contrast' and lum(t['TerminalBackground']) >= lum(content):
        fails.append('terminal not darker than content')
    for k in TEMP_TOKENS:
        c = t[k].split('@')[0]; ref, what = temperature_ref(t, k, m)
        if chroma(c) >= TEMP_CHROMA and hue_distance(hue(c), ref) > TEMP_HUE:
            fails.append(f'temperature: {k} {c} hue {hue(c):.0f} vs {what} {ref:.0f}')
    return fails


def temperature_ref(t, k, m):
    """The hue `k` must stay near: the tint's, except SyntaxComment under a near-neutral tint -> A's comment hue."""
    tint = t['SidebarTint']
    if k == 'SyntaxComment' and 0 < chroma(tint) < TEMP_CHROMA:
        return hue(SYNTAX_A[m]['Comment']), "A's comment"
    return hue(tint), 'tint'


def max_hue_distance(t, m):
    ds = [hue_distance(hue(t[k].split('@')[0]), temperature_ref(t, k, m)[0])
          for k in TEMP_TOKENS if chroma(t[k].split('@')[0]) >= TEMP_CHROMA]
    return max(ds, default=0.0)
