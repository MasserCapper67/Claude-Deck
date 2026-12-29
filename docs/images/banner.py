#!/usr/bin/env python3
"""Draws banner-dark.svg and banner-light.svg, with the mascot's poses taken from src/KDClawd.m.  usage: python3 docs/images/banner.py"""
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
for name, colours in {'dark': ('#141413', '#3D3B37', '#F5F4EF', '#98958C'), 'light': ('#FAF9F5', '#DAD7CC', '#1F1E1C', '#6B6860')}.items():
    (here / f'banner-{name}.svg').write_text(banner(*colours), encoding='utf-8', newline='\n')
