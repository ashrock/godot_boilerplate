"""Glyph atlas for 3D text: draws each character of a font into a same-size cell, packed into one sheet with a
SheetAtlas JSON layout, for BatchedText3D (floating numbers, HP, names: many labels, one draw call).

    python tools/make-glyph-atlas.py --out assets/atlas --name glyphs
    python tools/make-glyph-atlas.py --out assets/atlas --name glyphs --font assets/fonts/MyFont.ttf \
        --chars "0123456789+-x%" --cell 48x64 --outline 5

Ids are "glyph_<code point>" (glyph_48 is "0"), so any character works. Each frame also has "advance": the
character's real width in pixels, so "100" sets its digits side by side instead of one fixed step apart. Glyphs are white with a dark outline:
BatchedText3D tints the white per label and keeps the outline. Use only fonts you may ship (OFL, or your own).
Default characters: digits, + - / % x and space. Self-check: python tools/make-glyph-atlas.py --selftest
Last Updated At: 2026-11-12
@author Tenkai
"""
import argparse
import json
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

INK = (11, 14, 31, 255)
WIDTH = 2048
PAD = 2
DEFAULT_CHARS = '0123456789+-/%x '


def load_font(path, px):
    for name in ([path] if path else []) + ['arialbd.ttf', 'DejaVuSans-Bold.ttf']:
        try:
            return ImageFont.truetype(name, px)
        except OSError:
            if name == path:
                sys.exit(f'font not found: {path}')
    return ImageFont.load_default(size=px)


def glyph(char, font, w, h, outline):
    """The character centred in a w x h cell, and its advance: the width it takes in a line, in pixels (its ink,
    outline included; a space takes the font's own width), so BatchedText3D can set characters side by side."""
    img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    left, top, right, bottom = d.textbbox((0, 0), char, font=font, stroke_width=outline)
    d.text(((w - (right - left)) / 2 - left, (h - (bottom - top)) / 2 - top), char, font=font,
           fill=(255, 255, 255, 255), stroke_width=outline, stroke_fill=INK)
    ink = img.getbbox()
    advance = (ink[2] - ink[0]) if ink else round(font.getlength(char))
    return img, min(w, advance)


def make(out, name, chars, font_path, w, h, outline):
    """Write <name>_sheet.png and <name>_sheet.json; returns the layout."""
    font = load_font(font_path, int(h * 0.8))
    chars = ''.join(dict.fromkeys(chars))  # drop repeats, keep order
    per_row = min(len(chars), (WIDTH - PAD) // (w + PAD))
    rows = -(-len(chars) // per_row)
    width = (per_row * (w + PAD) + PAD + 3) // 4 * 4   # only as wide as needed: empty texture still costs memory
    height = (rows * (h + PAD) + PAD + 3) // 4 * 4
    sheet = Image.new('RGBA', (width, height), (0, 0, 0, 0))
    layout = {'image': f'{name}_sheet.png', 'size': [width, height], 'cell': [w, h], 'frames': []}
    for i, c in enumerate(chars):
        x, y = PAD + (i % per_row) * (w + PAD), PAD + (i // per_row) * (h + PAD)
        img, advance = glyph(c, font, w, h, outline)
        sheet.paste(img, (x, y))
        layout['frames'].append({'id': f'glyph_{ord(c)}', 'x': x, 'y': y, 'w': w, 'h': h, 'advance': advance})
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    sheet.save(out / f'{name}_sheet.png')
    (out / f'{name}_sheet.json').write_text(json.dumps(layout, indent=1))
    return layout


def selftest():
    with tempfile.TemporaryDirectory() as tmp:
        lay = make(tmp, 'g', '0123456789+-00', None, 48, 64, 5)
        ids = [f['id'] for f in lay['frames']]
        assert ids[0] == 'glyph_48' and ids[-1] == 'glyph_45' and len(ids) == 12, 'ids by code point, repeats dropped'
        assert all(f['w'] == 48 and f['h'] == 64 for f in lay['frames']), 'every cell the same size'
        sheet = Image.open(Path(tmp, 'g_sheet.png'))
        assert list(sheet.size) == lay['size'] and lay['size'][1] % 4 == 0, 'size matches, height a multiple of 4'
        f = lay['frames'][1]
        assert sheet.crop((f['x'], f['y'], f['x'] + 48, f['y'] + 64)).getbbox(), 'the "1" cell is not empty'
        adv = {fr['id']: fr['advance'] for fr in lay['frames']}
        assert 0 < adv['glyph_49'] < adv['glyph_48'] <= 48, '"1" is narrower than "0", both fit their cell'
        spaced = make(tmp, 's', 'a b', None, 48, 64, 5)['frames'][1]
        assert spaced['advance'] > 0, 'a space still takes room'
        many = make(tmp, 'm', ''.join(chr(c) for c in range(33, 127)), None, 48, 64, 5)
        assert len({(f['x'], f['y']) for f in many['frames']}) == 94, 'wraps to more rows without overlap'
    print('make-glyph-atlas self-check: all assertions passed')


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    p.add_argument('--out')
    p.add_argument('--name', default='glyphs')
    p.add_argument('--chars', default=DEFAULT_CHARS)
    p.add_argument('--font', help='a .ttf/.otf you may ship; default Arial Bold or DejaVu Sans Bold')
    p.add_argument('--cell', default='48x64', help='cell size WxH in pixels')
    p.add_argument('--outline', type=int, default=5)
    p.add_argument('--selftest', action='store_true')
    a = p.parse_args()
    if a.selftest:
        selftest()
    elif not a.out:
        p.error('--out is needed')
    else:
        cw, ch = (int(v) for v in a.cell.split('x'))
        lay = make(a.out, a.name, a.chars, a.font, cw, ch, a.outline)
        print(f"{len(lay['frames'])} glyphs, sheet {lay['size'][0]}x{lay['size'][1]} -> {a.out}")
