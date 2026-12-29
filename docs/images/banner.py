#!/usr/bin/env python3
"""Draws banner-*.svg and mascots-*.svg, with the poses taken from src/KDClawd.m and src/KDMascots.m and the colours from src/KDLook.m.  usage: python3 docs/images/banner.py"""
import re, pathlib
here = pathlib.Path(__file__).resolve().parent
code = (here.parent.parent / 'src/KDClawd.m').read_text(encoding='utf-8')
feet = re.search(r'#define FEET @"(.*?)"', code).group(1)
poses = {n: [feet if a == 'FEET' else a[2:-1] for a in re.findall(r'@".*?"|FEET', b)] for n, b in re.findall(r'static NSArray \*(\w+)\(void\) \{ return P\((.*?)\); \}', code)}
BITS = {'█': 15, '▛': 7, '▜': 11, '▟': 14, '▙': 13, '▐': 10, '▌': 5, '▀': 3, '▄': 12, '▘': 1, '▝': 2, '▖': 4, '▗': 8}   # 1 top left, 2 top right, 4 bottom left, 8 bottom right
FONT = {'C': '01110 10001 10000 10000 10000 10001 01110', 'l': '01100 00100 00100 00100 00100 00100 01110', 'a': '00000 00000 01110 00001 01111 10001 01111',
        'u': '00000 00000 10001 10001 10001 10001 01111', 'd': '00001 00001 01111 10001 10001 10001 01111', 'e': '00000 00000 01110 10001 11111 10000 01110',
        'D': '11110 10001 10001 10001 10001 10001 11110', 'c': '00000 00000 01110 10001 10000 10001 01110', 'k': '10000 10000 10010 10100 11000 10100 10010'}
SKIN = '#D77757'
# pose, seconds
SHOW = [('stand', 2.4), ('blink', .14), ('stand', 1.6), ('lookL', .5), ('lookR', .5), ('stand', .9), ('crouch', .09), ('dust', .09), ('armsUp', .32), ('crouch', .09), ('dust', .09), ('armsUp', .32), ('stand', 1.8), ('blink', .14), ('stand', .3)]

def rects(cells, fill):
    """One path for all cells of a colour, so no gaps show between them."""
    return f'<path fill="{fill}" d="' + ''.join(f'M{x:g} {y:g}h{w:g}v{h:g}h-{w:g}z' for x, y, w, h in cells) + '"/>' if cells else ''

def pose(rows, w, dim):
    h, skin, eyes, dots = w * 2, [], [], []
    for r, row in enumerate(rows):
        for c, k in enumerate(row):
            x, y = c * w, r * h
            if k == 'B': skin.append((x, y, w, h)); eyes.append((x, y + h * .75, w, h * .25))
            elif k in '·~': dots.append((x + w * .3, y + h * .6, w * .4, w * .3))
            q = BITS.get(k, 0)
            skin += [(x + (b & 1) * w / 2, y + (b >> 1) * h / 2, w / 2, h / 2) for b in range(4) if q >> b & 1]
            if k == '▛' and c > 1 and r < 2 and c + 1 < len(row) and row[c + 1] != ' ': eyes.append((x + w / 2, y + h / 2, w / 2, h / 2))
    return rects(skin, SKIN) + rects(eyes, '#000') + rects(dots, dim)

def word(text, s):
    return [((i * 6 + x) * s, y * s, s, s) for i, ch in enumerate(text) if ch != ' ' for y, row in enumerate(FONT[ch].split()) for x, on in enumerate(row) if on == '1']

def banner(bg, line, text, dim):
    total, t, spans = sum(s for _, s in SHOW), 0, {}
    for n, s in SHOW: spans.setdefault(n, []).append((t / total * 100, (t + s) / total * 100)); t += s
    css, body = [], []
    for n, sp in spans.items():
        keys = [f'0%{{opacity:{int(sp[0][0] == 0)}}}'] + [f'{a:.3f}%{{opacity:1}}' for a, _ in sp if a] + [f'{b:.3f}%{{opacity:0}}' for _, b in sp if b < 99.99]
        css.append(f'@keyframes {n}{{{"".join(keys)}}}#{n}{{opacity:{int(n == "stand")};animation:{n} {total:g}s step-end infinite}}')
        body.append(f'<g id="{n}">{pose(poses[n], 18, dim)}</g>')
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 300" width="1200" height="300" role="img" aria-label="Claude Deck: Claude Code on your iPad, with no computer needed">
<style>{"".join(css)}#cursor{{animation:cursor 1.1s step-end infinite}}@keyframes cursor{{50%{{opacity:0}}}}@media (prefers-reduced-motion:reduce){{*{{animation:none!important}}}}text{{font-family:ui-monospace,SFMono-Regular,Menlo,Consolas,"DejaVu Sans Mono",monospace}}</style>
<rect x="1.5" y="1.5" width="1197" height="297" rx="16" fill="{bg}" stroke="{line}" stroke-width="3"/>
<g transform="translate(136 96)">{"".join(body)}</g>
<g transform="translate(376 82)">{rects(word("Claude Deck", 11), text)}</g>
<text x="376" y="212" font-size="25" textLength="660" fill="{dim}">Claude Code on your iPad, no computer needed</text>
<rect id="cursor" x="1044" y="190" width="14" height="27" fill="{SKIN}"/>
</svg>
'''
# The mascots of the other companies: rows of square pixels, see KDMascots.m
def source(name): return (here.parent.parent / 'src' / name).read_text(encoding='utf-8')
art = {n: re.findall(r'@"(.*?)"', b) for n, b in re.findall(r'@"(\w+)": @\[(.*?)\]', source('KDMascots.m').split('@implementation')[0], re.S)}
assert all(len(p) == 12 and {len(r) for r in p} == {18} for p in art.values())
busy = {n: (a, b) for n, a, b in re.findall(r'@"(\w+)": @\[@"(\w+)", @"(\w+)"\]', re.search(r'busyOf:.*', source('KDMascots.m')).group(0))}
skins = {k: (m, int(c, 16)) for k, m, c in re.findall(r'@"(\w+)": @\[@"(\w+)", @0x([0-9A-F]{6}), @0x', source('KDLook.m'))}
skins['other'] = ('robot', int(re.search(r'x = @\[@"robot", @0x([0-9A-F]{6})', source('KDLook.m')).group(1), 16))
COMPANIES = [('claude', 'Claude'), ('deepseek', 'DeepSeek'), ('qwen', 'Qwen'), ('glm', 'GLM'), ('kimi', 'Kimi'), ('openrouter', 'OpenRouter'), ('other', 'any other')]

def pixels(rows, u, skin):
    rgb = [skin >> 16, skin >> 8 & 255, skin & 255]
    ink = {'b': rgb, 'l': [c + (255 - c) * .62 for c in rgb], 'd': [c * .65 for c in rgb], 'k': [0, 0, 0], 'w': [245] * 3, 's': [143, 212, 255], 'a': [242, 163, 59]}
    return ''.join(rects([(x * u, y * u, u, u) for y, row in enumerate(rows) for x, k in enumerate(row) if k == key], '#%02X%02X%02X' % tuple(round(c) for c in v)) for key, v in ink.items())

def strip(bg, line, text, dim):
    css, body, u = [], [], 6
    for i, (key, label) in enumerate(COMPANIES):
        if key == 'claude': look, moves = lambda n: pose(poses[n], 2 * u, dim), ('stand', 'blink', 'armsUp', 'stand')
        else: m, skin = skins[key]; look, moves = lambda n: pixels(art[n], u, skin), (m, m + 'Blink', *busy[m])
        rest, blink, a, b = moves; show, t, total = [(rest, 2.2), (blink, .13), (rest, 1.4), (a, .33), (b, .33), (a, .33), (b, .33), (rest, .9)], 0, 5.95; spans = {}
        for n, s in show: spans.setdefault(n, []).append((t / total * 100, (t + s) / total * 100)); t += s
        parts = []
        for n, sp in spans.items():
            stops = {0: 0}
            for x, y in sp: stops[round(y, 3)] = 0
            for x, y in sp: stops[round(x, 3)] = 1
            css.append(f'@keyframes {key}-{n}{{{"".join(f"{k:g}%{{opacity:{v}}}" for k, v in sorted(stops.items()) if k < 99.99)}}}#{key}-{n}{{opacity:{int(n == rest)};animation:{key}-{n} {total}s step-end {-i * .85:g}s infinite}}')
            parts.append(f'<g id="{key}-{n}">{look(n)}</g>')
        x = 12 + i * 168
        body.append(f'<g transform="translate({x + 84 - 9 * u} 42)">{"".join(parts)}</g><text x="{x + 84}" y="152" text-anchor="middle" font-size="19" fill="{text if key == "claude" else dim}">{label}</text>')
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 184" width="1200" height="184" role="img" aria-label="The mascots: {", ".join(l for _, l in COMPANIES)}">
<style>{"".join(css)}@media (prefers-reduced-motion:reduce){{*{{animation:none!important}}}}text{{font-family:ui-monospace,SFMono-Regular,Menlo,Consolas,"DejaVu Sans Mono",monospace}}</style>
<rect x="1.5" y="1.5" width="1197" height="181" rx="16" fill="{bg}" stroke="{line}" stroke-width="3"/>
{"".join(body)}
</svg>
'''

for name, colours in {'dark': ('#141413', '#3D3B37', '#F5F4EF', '#98958C'), 'light': ('#FAF9F5', '#DAD7CC', '#1F1E1C', '#6B6860')}.items():
    (here / f'banner-{name}.svg').write_text(banner(*colours), encoding='utf-8', newline='\n')
    (here / f'mascots-{name}.svg').write_text(strip(*colours), encoding='utf-8', newline='\n')
