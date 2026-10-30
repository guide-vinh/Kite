"""Generates the theme colorsets of App/Resources/Assets.xcassets from docs/design/themes/themes.json.

Run from anywhere: `python3 -I scripts/generate-theme-assets.py` (or `make themes`). Python 3 standard library only.

Output (never hand-edit it; edit themes.json and re-run):
- `Themes/<Folder>/<Token>.colorset` for every themed token of every theme (a namespace folder per theme, so the
  asset name is "<Folder>/<Token>"); light -> "any" appearance, dark -> "dark".
- High Contrast overrides of shared tokens (`Themes/HighContrast/<SharedToken>.colorset`) where its `_shared` differs
  from the other themes' `_shared`.
- The shared root colorsets from `_shared` (identical across the non-High-Contrast themes; asserted), and the root
  `AccentColor` (the app's global accent, `project.yml`) from Kite Sky.
- Root colorsets of themed tokens other than `AccentColor` are removed (they live in `Themes/KiteSky/`).

The output is deterministic: a second run changes nothing.
"""
import json
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
SOURCE = os.path.join(REPO, 'docs', 'design', 'themes', 'themes.json')
CATALOG = os.path.join(REPO, 'App', 'Resources', 'Assets.xcassets')
THEMES_DIR = os.path.join(CATALOG, 'Themes')

# themes.json id -> asset namespace folder (must match `ThemeID.assetNamespace` in App/Theme/ThemeID.swift).
FOLDERS = {
    'kiteSky': 'KiteSky', 'graphite': 'Graphite', 'paper': 'Paper',
    'fern': 'Fern', 'dusk': 'Dusk', 'contrast': 'HighContrast',
}
HIGH_CONTRAST = 'contrast'
DEFAULT_THEME = 'kiteSky'
GLOBAL_ACCENT = 'AccentColor'
NON_TOKEN_KEYS = ('_shared', '_sidebarEffective', 'ansi')
MODES = ('light', 'dark')
INFO = {'author': 'xcode', 'version': 1}
CHANNEL_MAX = 255


def fail(message):
    sys.stderr.write('generate-theme-assets: ' + message + '\n')
    sys.exit(1)


def parse(value):
    """'#RRGGBB' or '#RRGGBB@alpha' -> (r, g, b, alpha) with 8-bit channels."""
    hex_part, _, alpha = value.partition('@')
    if len(hex_part) != 7 or not hex_part.startswith('#'):
        fail('bad colour ' + repr(value))
    channels = [int(hex_part[i:i + 2], 16) for i in (1, 3, 5)]
    return channels + [float(alpha) if alpha else 1.0]


def color_entry(value):
    red, green, blue, alpha = parse(value)
    # Alpha is stored on the same 8-bit grid as the channels (e.g. 0.12 -> 31/255 -> "0.122").
    alpha_text = '%.3f' % (round(alpha * CHANNEL_MAX) / CHANNEL_MAX)
    return {
        'color-space': 'srgb',
        'components': {
            'red': '0x%02X' % red, 'green': '0x%02X' % green, 'blue': '0x%02X' % blue, 'alpha': alpha_text,
        },
    }


def colorset(light, dark):
    return {
        'colors': [
            {'color': color_entry(light), 'idiom': 'universal'},
            {
                'appearances': [{'appearance': 'luminosity', 'value': 'dark'}],
                'color': color_entry(dark),
                'idiom': 'universal',
            },
        ],
        'info': INFO,
    }


def write_json(path, content):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8') as handle:
        handle.write(json.dumps(content, indent=2) + '\n')


def write_colorset(folder, name, light, dark):
    write_json(os.path.join(folder, name + '.colorset', 'Contents.json'), colorset(light, dark))


def themed_tokens(mode_dict):
    """Token -> value for one theme and mode (ANSI expanded to TerminalANSI00...15)."""
    tokens = {k: v for k, v in mode_dict.items() if k not in NON_TOKEN_KEYS}
    ansi = mode_dict['ansi']
    if len(ansi) != 16:
        fail('expected 16 ANSI colours, got %d' % len(ansi))
    for index, value in enumerate(ansi):
        tokens['TerminalANSI%02d' % index] = value
    return tokens


def shared_base(themes):
    """The `_shared` dict of the non-High-Contrast themes; they must all be identical."""
    base = {m: themes[DEFAULT_THEME][m]['_shared'] for m in MODES}
    for theme_id, theme in themes.items():
        if theme_id == HIGH_CONTRAST:
            continue
        for m in MODES:
            if theme[m]['_shared'] != base[m]:
                fail('_shared of %s (%s) differs from %s' % (theme_id, m, DEFAULT_THEME))
    return base


def high_contrast_overrides(themes, base):
    """Shared tokens whose High Contrast value differs (in either mode) -> (light, dark)."""
    hc = {m: themes[HIGH_CONTRAST][m]['_shared'] for m in MODES}
    if any(set(hc[m]) != set(base[m]) for m in MODES):
        fail('High Contrast _shared has different keys')
    return {k: (hc['light'][k], hc['dark'][k]) for k in sorted(base['light'])
            if hc['light'][k] != base['light'][k] or hc['dark'][k] != base['dark'][k]}


def generate_themes(themes, overrides):
    if os.path.isdir(THEMES_DIR):
        shutil.rmtree(THEMES_DIR)
    write_json(os.path.join(THEMES_DIR, 'Contents.json'), {'info': INFO})
    names = None
    for theme_id, folder_name in FOLDERS.items():
        light, dark = (themed_tokens(themes[theme_id][m]) for m in MODES)
        if set(light) != set(dark) or (names is not None and set(light) != names):
            fail('theme %s has a different token set' % theme_id)
        names = set(light)
        folder = os.path.join(THEMES_DIR, folder_name)
        write_json(os.path.join(folder, 'Contents.json'), {'info': INFO, 'properties': {'provides-namespace': True}})
        for token in sorted(light):
            write_colorset(folder, token, light[token], dark[token])
        if theme_id == HIGH_CONTRAST:
            for token, (light_value, dark_value) in overrides.items():
                write_colorset(folder, token, light_value, dark_value)
    return names


def update_root(themes, base, tokens):
    for token in sorted(base['light']):
        write_colorset(CATALOG, token, base['light'][token], base['dark'][token])
    default = [themed_tokens(themes[DEFAULT_THEME][m]) for m in MODES]
    write_colorset(CATALOG, GLOBAL_ACCENT, default[0][GLOBAL_ACCENT], default[1][GLOBAL_ACCENT])
    for token in sorted(tokens - {GLOBAL_ACCENT}):
        path = os.path.join(CATALOG, token + '.colorset')
        if os.path.isdir(path):
            shutil.rmtree(path)


def main():
    with open(SOURCE, encoding='utf-8') as handle:
        themes = {k: v for k, v in json.load(handle).items() if not k.startswith('_')}
    if set(themes) != set(FOLDERS):
        fail('themes.json ids %s != %s' % (sorted(themes), sorted(FOLDERS)))
    base = shared_base(themes)
    overrides = high_contrast_overrides(themes, base)
    tokens = generate_themes(themes, overrides)
    update_root(themes, base, tokens)
    print('themes: %d x %d themed colorsets, %d shared, High Contrast overrides: %s'
          % (len(FOLDERS), len(tokens), len(base['light']), ', '.join(overrides) or 'none'))


if __name__ == '__main__':
    main()
