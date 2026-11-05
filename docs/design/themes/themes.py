"""Built-in themes: UI + terminal + editor palettes (light/dark), solved and measured with WCAG 2.x.
Round 5 tokens; round 6 (ADR 0029) adds the direction-A surface hierarchy, Syntax* tokens and EditorSelection
(`surfaces.py`). Run: python3 -I themes.py  -> themes.json (in this directory); then `make themes`."""
import sys, os, json
sys.dont_write_bytecode = True  # `import surfaces` must not leave __pycache__ in docs/
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wcag import *
import surfaces
import rail  # project rail tokens (brief 28)
import shell  # Floating Glass tokens (brief 27 round 2, spec docs/design/floating-glass/)

WINDOW = {'light': '#ECECEC', 'dark': '#1E1E1E'}
MATERIAL = {'light': '#F2F1F4@0.9', 'dark': '#262628@0.9'}
TINT_OPACITY = 0.3  # direction A: sidebar material with the theme tint at ~30 % (round 4: 60 %)
GLOW = {'light': 0.16, 'dark': 0.19}
WHITE = '#FFFFFF'
# Theme-independent tokens (shared by every theme, verified on each theme's surfaces).
SHARED = {
 'light': dict(StatusAddedBadge='#28CD41@0.12', StatusAddedText='#1D7633', StatusDeletedBadge='#FF3B30@0.10',
   StatusDeletedText='#CA0014', StatusRenamedBadge='#007AFF@0.10', StatusRenamedText='#0040DD',
   StatusCopiedBadge='#AF52DE@0.10', StatusCopiedText='#8944AB', StatusTypeChangedBadge='#59ADC4@0.15',
   StatusTypeChangedText='#006C9C', StatusUntrackedBadge='#8E8E93@0.12', StatusUntrackedText='#646468',
   StatusConflictedBadge='#D92C22', StatusConflictedText='#FFFFFF', StatusBadgeOnSelection='#000000@0.20',
   ErrorBannerBackground='#FF3B30@0.10', NoticeBackground='#FFCC00@0.16', RunningIndicator='#248A3D',
   StatusModifiedText='#B25E00'),
 'dark': dict(StatusAddedBadge='#32D74B@0.18', StatusAddedText='#30DB5B', StatusDeletedBadge='#FF453A@0.18',
   StatusDeletedText='#FF7069', StatusRenamedBadge='#0A84FF@0.20', StatusRenamedText='#4FA4FF',
   StatusCopiedBadge='#BF5AF2@0.20', StatusCopiedText='#DA8FFF', StatusTypeChangedBadge='#6AC4DC@0.20',
   StatusTypeChangedText='#5DE6FF', StatusUntrackedBadge='#98989D@0.18', StatusUntrackedText='#AEAEB2',
   StatusConflictedBadge='#D0302A', StatusConflictedText='#FFFFFF', StatusBadgeOnSelection='#000000@0.20',
   ErrorBannerBackground='#FF453A@0.16', NoticeBackground='#FFD60A@0.12', RunningIndicator='#30D158',
   StatusModifiedText='#E0A03A'),
}
SLOTS = ['black','red','green','yellow','blue','magenta','cyan','white']
ANSI_NAMES = SLOTS + ['bright'+s.capitalize() for s in SLOTS]
# ANSI (hue, sat) defaults from round 4 (r4tools/ansi.py); themes shift black/white hue and a few accents.
H_L = dict(black=(220,.12),red=(4,.70),green=(140,.60),yellow=(40,.90),blue=(212,.80),magenta=(285,.55),cyan=(188,.75),white=(220,.10))
HB_L = dict(black=(220,.10),red=(0,.85),green=(135,.75),yellow=(45,1.0),blue=(205,.95),magenta=(295,.70),cyan=(182,.90),white=(220,.08))
H_D = dict(black=(218,.14),red=(4,.72),green=(140,.45),yellow=(40,.72),blue=(212,.80),magenta=(285,.55),cyan=(188,.55),white=(218,.12))
HB_D = dict(black=(218,.12),red=(2,.85),green=(138,.55),yellow=(45,.85),blue=(205,.90),magenta=(295,.65),cyan=(182,.65),white=(218,.10))
# Contrast targets per slot (normal, bright) -- light: lightest colour meeting target; dark: darkest.
T_L = dict(black=(13.0,9.5), white=(7.6,7.0)); T_L_DEF=(7.6,7.05)
T_D = dict(black=(7.0,7.6), white=(11.5,14.5)); T_D_DEF=(7.1,9.6)

def tone(h, s=None): return h  # readability helper for spec tables

# ---- Theme specs -------------------------------------------------------------------------------------------
# Fixed values are design choices; keys under 'solve' are solved for the thresholds (hue, sat).
THEMES = [
 dict(id='kiteSky', name='Kite Sky', vi='Kite Sky', shipped=True,
   personality='Brand default: sky-tinted surfaces, ink-navy text, Kite blue + sun amber.',
   light=dict(SidebarTint='#E7F1FA', ContentBackground='#FBFDFF', CardBackground='#F3F8FD', TabStripBackground='#E9F1F9',
     Separator='#14243A@0.10', Label='#14243A', SecondaryLabel='#4E6077', AccentColor='#1877D2', AccentText='#1563B4',
     AccentSoft='#1877D2@0.12', SelectionFill='#1877D2', SelectionUnfocused='#9DBFE3', SunFill='#F59E0B@0.15',
     SunText='#A14A06', SunStroke='#F59E0B@0.45', HeroTop='#DFEFFC', HeroBottom='#F3F8FE', TreeIndentGuide='#000000@0.06',
     TerminalBackground='#F4F8FC', TerminalForeground='#17263A', TerminalCursor='#1873CC', TerminalSelection='#1877D2@0.16',
     ansi=['#292C34','#97231B','#175B2E','#6B4906','#114F97','#792B93','#0E5763','#4A4F5A',
           '#3D414A','#AA0E0E','#0E6223','#6B5000','#045793','#8F1B9A','#055E61','#50555E']),
   dark=dict(SidebarTint='#13202F', ContentBackground='#18212C', CardBackground='#1C2938', TabStripBackground='#132131',
     Separator='#FFFFFF@0.08', Label='#E6EEF7', SecondaryLabel='#9FB2C8', AccentColor='#4AA6F0', AccentText='#6DB8F5',
     AccentSoft='#4AA6F0@0.18', SelectionFill='#1F6CC0', SelectionUnfocused='#304B68', SunFill='#F59E0B@0.20',
     SunText='#FFC56B', SunStroke='#F59E0B@0.45', HeroTop='#152F4A', HeroBottom='#111C2B', TreeIndentGuide='#FFFFFF@0.07',
     TerminalBackground='#0F1A28', TerminalForeground='#E1EBF5', TerminalCursor='#4AA6F0', TerminalSelection='#4AA6F0@0.24',
     ansi=['#9CA5B4','#EB8B84','#48BA6E','#D69B23','#6BA9EF','#CB8FDF','#3BB4C6','#CED2D8',
           '#A4ACB8','#F8ADAA','#6DD58C','#EDB91D','#83C8F8','#E8ACED','#45D3D7','#E8EAEC'])),
 dict(id='graphite', name='Graphite', vi='Graphite',
   personality='Neutral native: true greys like Finder/Xcode, system-blue accent, no tint.',
   accentHue=(212,.88), sunHue=(32,.95), ansiHue=None,
   light=dict(SidebarTint='#EDEDEF', ContentBackground='#FFFFFF', CardBackground='#F5F5F7', TabStripBackground='#EEEEF0',
     Separator='#000000@0.10', Label='#1D1D1F', SecondaryLabel='#5D5D63', AccentColor='#0A72E0', AccentSoft='#0A72E0@0.12',
     SunFill='#F59E0B@0.15', SunStroke='#F59E0B@0.45', HeroTop='#E9E9EC', HeroBottom='#F7F7F9', TreeIndentGuide='#000000@0.06',
     TerminalBackground='#F7F7F8', TerminalForeground='#1D1D1F', TerminalSelection='#0A72E0@0.16', unf=(220,.08)),
   dark=dict(SidebarTint='#232325', ContentBackground='#1E1E20', CardBackground='#28282B', TabStripBackground='#1B1B1D',
     Separator='#FFFFFF@0.08', Label='#EDEDF0', SecondaryLabel='#A1A1A8', AccentColor='#3D95F5', AccentSoft='#3D95F5@0.18',
     SunFill='#F59E0B@0.20', SunStroke='#F59E0B@0.45', HeroTop='#2B2B30', HeroBottom='#1C1C1E', TreeIndentGuide='#FFFFFF@0.07',
     TerminalBackground='#161618', TerminalForeground='#EAEAEE', TerminalSelection='#3D95F5@0.24', unf=(220,.06))),
 dict(id='paper', name='Paper', vi='Giấy',
   personality='Warm sepia: cream paper, brown ink, terracotta accent; espresso at night.',
   accentHue=(20,.68), sunHue=(42,.95), ansiHue=36,
   light=dict(SidebarTint='#F0E6D4', ContentBackground='#FCF8F0', CardBackground='#F6EFE1', TabStripBackground='#EFE5D3',
     Separator='#3A2A18@0.12', Label='#2E2418', SecondaryLabel='#685641', AccentColor='#C0602A', AccentSoft='#C0602A@0.14',
     SunFill='#D9A21B@0.20', SunStroke='#D9A21B@0.55', HeroTop='#F3E3C8', HeroBottom='#FBF6EC', TreeIndentGuide='#3A2A18@0.08',
     TerminalBackground='#FAF4E8', TerminalForeground='#2E2418', TerminalSelection='#C0602A@0.16', unf=(32,.45)),
   dark=dict(SidebarTint='#251D15', ContentBackground='#1E1813', CardBackground='#2A221A', TabStripBackground='#211A13',
     Separator='#FFF2DE@0.09', Label='#F1E6D5', SecondaryLabel='#BBA78D', AccentColor='#E4895A', AccentSoft='#E4895A@0.18',
     SunFill='#E0B44A@0.20', SunStroke='#E0B44A@0.45', HeroTop='#3A2A1A', HeroBottom='#1C1611', TreeIndentGuide='#FFF2DE@0.07',
     TerminalBackground='#1A1510', TerminalForeground='#F2E7D6', TerminalSelection='#E4895A@0.24', unf=(28,.28))),
 dict(id='fern', name='Fern', vi='Dương xỉ',
   personality='Forest calm: sage-tinted surfaces, pine text, fern-green accent, deep moss at night.',
   accentHue=(150,.62), sunHue=(36,.95), ansiHue=150,
   light=dict(SidebarTint='#E3EFE6', ContentBackground='#F9FDFA', CardBackground='#EEF6F0', TabStripBackground='#E5F0E8',
     Separator='#16291D@0.10', Label='#15291D', SecondaryLabel='#4A6152', AccentColor='#258A55', AccentSoft='#258A55@0.13',
     SunFill='#F59E0B@0.15', SunStroke='#F59E0B@0.45', HeroTop='#D9EDDF', HeroBottom='#F4FAF5', TreeIndentGuide='#16291D@0.07',
     TerminalBackground='#F3F8F3', TerminalForeground='#16291D', TerminalSelection='#258A55@0.16', unf=(148,.32)),
   dark=dict(SidebarTint='#12201A', ContentBackground='#16211B', CardBackground='#1C2B23', TabStripBackground='#111F18',
     Separator='#E8FFF0@0.08', Label='#E2EFE6', SecondaryLabel='#9CB8A5', AccentColor='#4CC38A', AccentSoft='#4CC38A@0.18',
     SunFill='#F59E0B@0.20', SunStroke='#F59E0B@0.45', HeroTop='#183526', HeroBottom='#111C16', TreeIndentGuide='#E8FFF0@0.07',
     TerminalBackground='#0F1A14', TerminalForeground='#E0F0E5', TerminalSelection='#4CC38A@0.24', unf=(150,.30))),
 dict(id='dusk', name='Dusk', vi='Hoàng hôn',
   personality='Rose twilight: blush surfaces, plum ink, rose accent; plum-night dark.',
   accentHue=(338,.62), sunHue=(30,.95), ansiHue=330,
   light=dict(SidebarTint='#F5E7ED', ContentBackground='#FFFBFC', CardBackground='#FAF0F4', TabStripBackground='#F4E6EC',
     Separator='#2E1A26@0.10', Label='#2E1A26', SecondaryLabel='#6C5061', AccentColor='#C8457A', AccentSoft='#C8457A@0.12',
     SunFill='#F59E0B@0.15', SunStroke='#F59E0B@0.45', HeroTop='#F6DCE7', HeroBottom='#FDF6F9', TreeIndentGuide='#2E1A26@0.07',
     TerminalBackground='#FBF4F7', TerminalForeground='#2E1A26', TerminalSelection='#C8457A@0.15', unf=(335,.40)),
   dark=dict(SidebarTint='#22161F', ContentBackground='#1F1620', CardBackground='#2A1E2B', TabStripBackground='#1C131C',
     Separator='#FFE8F2@0.08', Label='#F4E7EF', SecondaryLabel='#C2A7B8', AccentColor='#F07AA8', AccentSoft='#F07AA8@0.18',
     SunFill='#F59E0B@0.20', SunStroke='#F59E0B@0.45', HeroTop='#3A1B30', HeroBottom='#1B131B', TreeIndentGuide='#FFE8F2@0.07',
     TerminalBackground='#1A1219', TerminalForeground='#F3E5EE', TerminalSelection='#F07AA8@0.24', unf=(325,.25))),
 dict(id='contrast', name='High Contrast', vi='Tương phản cao',
   personality='Maximum legibility: pure white/black, ≥ 7:1 text, bold cobalt accent, crisp separators.',
   accentHue=(218,1.0), sunHue=(30,1.0), ansiHue=None, text=7.0,
   light=dict(SidebarTint='#FFFFFF', ContentBackground='#FFFFFF', CardBackground='#F2F2F2', TabStripBackground='#EFEFEF',
     Separator='#000000@0.45', Label='#000000', SecondaryLabel='#333333', AccentColor='#0047CC', AccentSoft='#0047CC@0.14',
     SunFill='#F59E0B@0.22', SunStroke='#B36B00@0.90', HeroTop='#FFFFFF', HeroBottom='#FFFFFF', TreeIndentGuide='#000000@0.30',
     TerminalBackground='#FFFFFF', TerminalForeground='#000000', TerminalSelection='#0047CC@0.20', unf=(218,.55)),
   dark=dict(SidebarTint='#000000', ContentBackground='#000000', CardBackground='#141414', TabStripBackground='#0A0A0A',
     Separator='#FFFFFF@0.45', Label='#FFFFFF', SecondaryLabel='#D6D6D6', AccentColor='#5CB0FF', AccentSoft='#5CB0FF@0.22',
     SunFill='#F59E0B@0.24', SunStroke='#FFB340@0.90', HeroTop='#000000', HeroBottom='#000000', TreeIndentGuide='#FFFFFF@0.30',
     TerminalBackground='#000000', TerminalForeground='#FFFFFF', TerminalSelection='#5CB0FF@0.34', unf=(214,.45))),
]

def dimratio(fg, bg):
    a, _ = rgb(fg); b, _ = rgb(bg); c = [(a[i] + b[i]) / 2 for i in range(3)]
    f = lambda v: v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    l1 = 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2]); l2 = lum(bg)
    return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)

def fix_secondary(t, m, txt):
    """Move SecondaryLabel's lightness away from the surfaces until every secondary text pair passes."""
    import colorsys
    c, _ = rgb(t['SecondaryLabel']); h, l, s = colorsys.rgb_to_hls(*c); dark = m == 'dark'
    sb = sidebar(m, t); glow = t['AccentColor'].split('@')[0] + '@%.2f' % GLOW[m]
    bgs = [[sb], [t['ContentBackground']], [t['CardBackground']], [t['TabStripBackground']], [t['HeroTop']],
           [t['HeroBottom']], [t['HeroTop'], glow], [t['TerminalBackground']],
           [t['ContentBackground'], t['AccentSoft']]]  # line numbers on the editor's current-line band
    while min(cr(hx(colorsys.hls_to_rgb(h, l, s)), b) for b in bgs) < txt + 0.05:
        l += 0.002 if dark else -0.002
    t['SecondaryLabel'] = hx(colorsys.hls_to_rgb(h, l, s))

def sidebar(m, t): return flatten([WINDOW[m], MATERIAL[m], t['SidebarTint'].split('@')[0] + '@%.2f' % TINT_OPACITY])

def solve_tokens(th, m):
    t = dict(th[m]); dark = m == 'dark'
    surfaces.solve_surfaces(th, m, t, sidebar)
    if th.get('shipped'):
        t['PrimaryButtonFill'] = t['SelectionFill']; return t
    sb = sidebar(m, t); tabs = t['TabStripBackground']; txt = th.get('text', 4.5) + 0.1
    fix_secondary(t, m, th.get('text', 4.5))
    ah, asat = th['accentHue']
    # Focused selection / primary button: white text >= 4.6 (lightest passing hue in both modes).
    t['SelectionFill'] = solve(ah, asat * (0.85 if dark else 1), lambda c: cr(WHITE, c) >= max(4.6, txt), True)
    t['PrimaryButtonFill'] = t['SelectionFill']
    # Accent as text: on sidebar, on chip, on tab strip, on content.
    ok = lambda c: min(cr(c, [sb, t['AccentSoft']]), cr(c, tabs), cr(c, t['ContentBackground']), cr(c, sb)) >= txt
    t['AccentText'] = solve(ah, asat, ok, not dark) if not dark else solve(ah, asat, ok, False)
    # Sun text: on SunFill over sidebar / tab strip, on content.
    sh, ss = th['sunHue']
    ok = lambda c: min(cr(c, [sb, t['SunFill']]), cr(c, [tabs, t['SunFill']]), cr(c, t['ContentBackground'])) >= txt
    t['SunText'] = solve(sh, ss, ok, not dark) if not dark else solve(sh, ss, ok, False)
    # Unfocused selection: >= 1.65 vs sidebar, label >= text, secondary >= 3 on it.
    uh, us = t.pop('unf')
    def unf_ok(c):
        return (cr(c, sb) >= 1.65 and cr(t['Label'], [sb, c]) >= txt and cr(t['SecondaryLabel'], [sb, c]) >= 3.1)
    t['SelectionUnfocused'] = solve(uh, us, unf_ok, not dark) if not dark else solve(uh, us, unf_ok, False)
    # Terminal cursor: background on cursor >= 4.6 and cursor on bg >= 3.
    bg = t['TerminalBackground']
    ok = lambda c: cr(bg, c) >= 4.6 and cr(c, bg) >= 3
    t['TerminalCursor'] = solve(ah, asat, ok, not dark) if not dark else solve(ah, asat, ok, False)
    t['ansi'] = solve_ansi(th, m, bg)
    return t

def solve_ansi(th, m, bg):
    dark = m == 'dark'; hs = th.get('ansiHue')
    base, bright = (H_D, HB_D) if dark else (H_L, HB_L)
    tg, tdef = (T_D, T_D_DEF) if dark else (T_L, T_L_DEF)
    bump = 1.0 if th['id'] == 'contrast' else 0.0   # High Contrast: every slot >= 8
    out = []
    for group, table in ((0, base), (1, bright)):
        for k in SLOTS:
            h, s = table[k]
            if k in ('black', 'white') and hs is not None: h = hs; s = min(s, 0.14)
            if k in ('black', 'white') and hs is None: s = 0.0
            target = tg.get(k, tdef)[group] + bump
            ok = lambda c: cr(c, bg) >= target
            out.append(solve(h, s, ok, False) if dark else solve(h, s, ok, True))
    return out

BADGES = ['Added', 'Deleted', 'Renamed', 'Copied', 'TypeChanged', 'Untracked', 'Conflicted']

def solve_badge(text, badge, sidebars, target, dark):
    import colorsys
    c, _ = rgb(text); h, l, s = colorsys.rgb_to_hls(*c)
    while min(cr(hx(colorsys.hls_to_rgb(h, l, s)), [sb, badge]) for sb in sidebars) < target:
        l += 0.002 if dark else -0.002
    return hx(colorsys.hls_to_rgb(h, l, s))

def retune_shared():
    """Shared badge letters: darken (light) / lighten (dark) only as far as the worst theme sidebar needs."""
    for m in ('light', 'dark'):
        sbs = [sidebar(m, th[m]) for th in THEMES if th['id'] != 'contrast']
        for b in BADGES[:-1]:
            k = f'Status{b}Text'; old = SHARED[m][k]
            SHARED[m][k] = solve_badge(old, SHARED[m][f'Status{b}Badge'], sbs, 4.55, m == 'dark')
            if SHARED[m][k] != old: RETUNED.append((m, k, old, SHARED[m][k]))
        # The status letters sit bare on the glass (Floating Glass spec §9; the M letter is spec §15 Q5): every glass
        # backdrop of every theme, every row state (rest, hover, unfocused selection = pressed plate).
        backdrops = [b for th in THEMES if th['id'] != 'contrast' for b in letter_backdrops(th, m)]
        for k in LETTERS:
            old = SHARED[m][k]
            SHARED[m][k] = solve_on(old, backdrops, 4.55, m == 'dark')
            if SHARED[m][k] != old: RETUNED.append((m, k, old, SHARED[m][k]))
RETUNED = []
# The status letters drawn without a badge plate (the conflict letter keeps its StatusConflictedBadge).
LETTERS = [f'Status{b}Text' for b in BADGES[:-1]] + ['StatusModifiedText']

def letter_backdrops(th, m):
    return shell.modified_letter_backdrops(th['id'], m, th[m], sidebar, MATERIAL, TINT_OPACITY)

def solve_on(text, backdrops, target, dark):
    """Move `text`'s lightness (hue and saturation kept) until it reaches `target` on every backdrop."""
    import colorsys
    c, _ = rgb(text); h, l, s = colorsys.rgb_to_hls(*c)
    while min(cr(hx(colorsys.hls_to_rgb(h, l, s)), b) for b in backdrops) < target:
        l += 0.002 if dark else -0.002
    return hx(colorsys.hls_to_rgb(h, l, s))

def badge_set(th, m, t):
    sh = dict(SHARED[m])
    if th.get('text', 4.5) > 4.5:
        for b in BADGES[:-1]:
            k = f'Status{b}Text'
            sh[k] = solve_badge(sh[k], sh[f'Status{b}Badge'], [sidebar(m, t)], th['text'] + 0.05, m == 'dark')
        import colorsys
        c, _ = rgb(sh['StatusConflictedBadge']); h, l, s = colorsys.rgb_to_hls(*c)
        while cr(WHITE, hx(colorsys.hls_to_rgb(h, l, s))) < th['text'] + 0.05: l -= 0.002
        sh['StatusConflictedBadge'] = hx(colorsys.hls_to_rgb(h, l, s))
        for k in LETTERS:
            sh[k] = solve_on(sh[k], letter_backdrops(th, m), th['text'] + 0.05, m == 'dark')
        # The running dot on the rail's pressed / current plate (High Contrast's ink plate in light, piece C).
        sh['RunningIndicator'] = solve_on(sh['RunningIndicator'], letter_backdrops(th, m), 3.05, m == 'dark')
    return sh

def pairs(t, m, txt):
    sb = sidebar(m, t); sh = t['_shared']; main = t['ContentBackground']; card = t['CardBackground']
    tabs = t['TabStripBackground']; term = t['TerminalBackground']; L = t['Label']; S = t['SecondaryLabel']
    glow = t['AccentColor'].split('@')[0] + '@%.2f' % GLOW[m]
    P = []
    def p(group, name, thr, fg, layers): P.append((group, name, thr, cr(fg, layers)))
    for nm, bgl in [('sidebar', [sb]), ('main', [main]), ('card', [card]), ('tab strip', [tabs]), ('hero top', [t['HeroTop']]),
                    ('hero bottom', [t['HeroBottom']]), ('hero glow', [t['HeroTop'], glow])]:
        p('text', f'Label on {nm}', txt, L, bgl); p('text', f'Secondary on {nm}', txt, S, bgl)
    p('text', 'Secondary on terminal surface', txt, S, [term])
    p('text', 'White on SelectionFill / button', txt, WHITE, [t['SelectionFill']])
    p('text', 'AccentText on sidebar', txt, t['AccentText'], [sb])
    p('text', 'AccentText on chip (AccentSoft/sidebar)', txt, t['AccentText'], [sb, t['AccentSoft']])
    p('text', 'AccentText on tab strip', txt, t['AccentText'], [tabs])
    p('text', 'SunText on SunFill/sidebar', txt, t['SunText'], [sb, t['SunFill']])
    p('text', 'SunText on SunFill/tab strip', txt, t['SunText'], [tabs, t['SunFill']])
    p('text', 'SunText on content', txt, t['SunText'], [main])
    p('text', 'Label on error banner', txt, L, [main, sh['ErrorBannerBackground']])
    p('text', 'Label on notice', txt, L, [term, sh['NoticeBackground']])
    p('text', 'Label on unfocused selection', txt, L, [sb, t['SelectionUnfocused']])
    for st in ['Added', 'Deleted', 'Renamed', 'Copied', 'TypeChanged', 'Untracked', 'Conflicted']:
        p('text', f'Badge {st}', txt, sh[f'Status{st}Text'], [sb, sh[f'Status{st}Badge']])
    p('text', 'Badge on selected row', 4.5, WHITE, [t['SelectionFill'], sh['StatusBadgeOnSelection']])
    p('nontext', 'Accent on sidebar', 3, t['AccentColor'], [sb])
    p('nontext', 'Accent on tab strip', 3, t['AccentColor'], [tabs])
    p('nontext', 'Running dot on tab strip', 3, sh['RunningIndicator'], [tabs])
    p('nontext', 'Secondary on unfocused selection', 3, S, [sb, t['SelectionUnfocused']])
    p('selection', 'Unfocused selection vs sidebar', 1.6, t['SelectionUnfocused'], [sb])
    fg = t['TerminalForeground']
    p('term', 'Terminal fg', 7, fg, [term])
    p('term', 'Terminal fg on selection', 4.5, fg, [term, t['TerminalSelection']])
    p('term', 'Cursor text (bg on cursor)', 4.5, term, [t['TerminalCursor']])
    p('term', 'Cursor on bg', 3, t['TerminalCursor'], [term])
    P.append(('dimfg', 'Dim default fg (SwiftTerm 50 % blend)', 3.0 if m == 'light' else 4.5, dimratio(fg, term)))
    for n, c in zip(ANSI_NAMES, t['ansi']): p('ansi', f'ANSI {n}', 7, c, [term])
    for n, c in zip(ANSI_NAMES, t['ansi']): P.append(('dim', f'ANSI {n} dim', 0, dimratio(c, term)))
    surfaces.editor_pairs(t, txt, p)
    surfaces.separation_pairs({'id': t['_id']}, t, sb, p)
    rail.rail_pairs(t, txt, p)
    shell.shell_pairs(t['_id'], t, m, txt, p, MATERIAL, TINT_OPACITY)
    return P, sb

def main():
    here = os.path.dirname(os.path.abspath(__file__)); out = {}; md = []; fails = []
    retune_shared()
    for th in THEMES:
        out[th['id']] = dict(name=th['name'], vi=th['vi'], personality=th['personality'])
        for m in ('light', 'dark'):
            t = solve_tokens(th, m); txt = th.get('text', 4.5); t['_shared'] = badge_set(th, m, t)
            surfaces.solve_editor(th, m, t); t['_id'] = th['id']
            shell.solve_shell(th['id'], m, t, sidebar)
            rail.solve_rail(th, m, t)  # The rail sits on the glass: after the glass tokens.
            P, sb = pairs(t, m, txt); t['_sidebarEffective'] = sb; del t['_id']
            fails += [f"{th['name']} {m}: {f}" for f in surfaces.structure_fails(th, m, t)]
            fails += [f"{th['name']} {m}: {f}" for f in shell.structure_fails(th['id'], t, sb)]
            out[th['id']][m] = t
            for g, n, thr, v in P:
                if thr and v < thr - 1e-9: fails.append(f"{th['name']} {m}: {n} {v:.2f} < {thr}")
            mins = {}
            for g, n, thr, v in P:
                if g not in mins or v < mins[g][1]: mins[g] = (n, v)
            out[th['id']][m + 'Pairs'] = [(g, n, thr, round(v, 2)) for g, n, thr, v in P]
            out[th['id']][m + 'Min'] = {g: (n, round(v, 2)) for g, (n, v) in mins.items()}
            out[th['id']][m + 'Min']['hue'] = ('max hue distance to SidebarTint (comment: A under a near-neutral tint)', round(surfaces.max_hue_distance(t, m), 1))
    json.dump(out, open(os.path.join(here, 'themes.json'), 'w'), indent=1, ensure_ascii=False)
    out['_retunedShared'] = RETUNED; print('RETUNED', RETUNED)
    print('FAILS:', len(fails)); [print(' ', f) for f in fails]
    for k, v in out.items():
        if k.startswith('_'): continue
        for m in ('light', 'dark'):
            mm = v[m + 'Min']
            print(f"{v['name']:14s} {m:5s} " + '  '.join(f"{g}={x[1]:.2f}" for g, x in mm.items()))
if __name__ == '__main__': main()
