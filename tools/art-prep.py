"""Turns generated images (local Wan2GP / Z-Image, or any painting) into game-ready art. Four jobs:

    tileset   seamless textures -> a platformer tileset: a shaped edge piece for every neighbour combination, thin
              platforms, plus painted bridge and animated tiles; sheets + a JSON layout
    preview   draws a sample map (or your own ASCII map) with a tileset exactly as the game will, to check it first
    cutout    a character or prop painted on plain white -> transparent PNG, trimmed, scaled to a height
    layer     a wide background -> a parallax layer that repeats with no seam (all near-white keyed out if asked)

    python tools/art-prep.py tileset --body rock.png --top moss.png --platform bamboo.png --anim water.png \
        --out assets/tiles --name cave
    python tools/art-prep.py preview --tiles assets/tiles/cave.json --out cave-preview.png [--map map.txt] [--bg far.png]
    python tools/art-prep.py cutout --in hero.png --out assets/sprites/hero.png --height 96
    python tools/art-prep.py layer --in mid.png --out assets/parallax/mid.png --height 540 --key

TILESET. Ground is drawn the way platformer tilesets are: every solid tile looks at its 8 neighbours. An open top gets
a grass cap with blades that overhangs the rock, an open side a rounded rocky edge, an open underside a lumpy one,
outer corners are rounded, and a missing diagonal (an inside corner) gets a notch; all outlined in ink, to sit with
hand-drawn sprites. That's the standard 47-piece "blob" set: neighbour bits N=1, NE=2, E=4, SE=8, S=16, SW=32,
W=64, NW=128, a corner bit kept only when both sides next to it are solid (blobMask()); 255 = an interior tile.
The terrain sheet stores each piece's SHAPE, not its colours: R = how much rock, G = how much grass, B = shading,
A = coverage; what's left of A is ink. The game's terrain shader (TerrainTiles in the template) paints rock and grass
from the two seamless textures by world position, so every tile continues the same painting with no repeats, and
the sheet stays tiny (51 tiles). Edge wobble repeats every tile, so grass lines and rock sides join across tiles.
Also: terrain platforms (thin, one-way: left, mid, right, single) and a painted deco sheet: bamboo bridge pieces
(one-way) and an animated tile (water; loops in time and stacks without a seam). Collision: solid tiles are full
squares; platforms and bridges are one-way, top half.
JSON: {"tile", "terrain": {"atlas", "rock", "grass", "texture_px", "ink", "blob": {mask: [x, y]}, "platforms":
{kind: [x, y]}}, "deco": {"atlas", "tiles": {id: {"x", "y", "solid", "one_way", "frames"?}}}}
CUT-OUTS: only white connected to the image's border becomes see-through, so white inside a character (eyes, teeth)
stays. A 1 px fringe is trimmed so no white halo shows on dark backgrounds.
Self-check: python tools/art-prep.py --selftest
Last Updated At: 2026-11-13
@author Tenkai
"""
import argparse
import json
import math
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

MARK = (255, 0, 255)
INK = (11, 14, 31)
N, NE, E, SE, S, SW, W, NW = 1, 2, 4, 8, 16, 32, 64, 128
SS = 4                 # supersampling: shapes are drawn 4x and shrunk, for smooth anti-aliased edges and ink
TEXTURE_TILES = 8      # the seamless textures span 8 tiles before they repeat


# ==================== TILESET ====================
def blobMask(bits):
    """Keep a corner bit only when both sides next to it are set (the 47-piece reduction)"""
    m = bits & (N | E | S | W)
    for corner, a, b in ((NE, N, E), (SE, S, E), (SW, S, W), (NW, N, W)):
        if bits & corner and bits & a and bits & b:
            m |= corner
    return m


def _all_masks():
    return sorted({blobMask(b) for b in range(256)})


def _wob(u, t, phase, amp):
    """A smooth wobble along an edge that repeats exactly every tile, so edges join across tiles"""
    k = 2 * math.pi / t
    return amp * (0.6 * math.sin(k * u + phase) + 0.4 * math.sin(2 * k * u + phase * 1.7) + 0.2 * math.sin(3 * k * u))


class _Edges:
    """Edge profiles shared by every tile (period = one tile), in 1x pixels"""

    def __init__(self, t):
        self.t = t
        self.top = [5.5 + _wob(u, t, 0.4, 0.8) for u in range(t)]
        self.band = [9.5 + _wob(u, t, 2.1, 1.6) for u in range(t)]
        # Grass tufts: rounded bumps 4 px wide every 4 px, a taller one now and then (wide enough to stay green)
        self.blade = [3.4 * math.sin(math.pi * (u % 4 + 0.5) / 4.0) ** 0.6 + (1.4 if u % 16 in (5, 6) else 0) for u in range(t)]
        self.side = [3.5 + _wob(u, t, 1.3, 1.2) for u in range(t)]
        self.bottom = [5.0 + 2.2 * abs(math.sin(2 * math.pi * u / t * 2 + 0.6)) + _wob(u, t, 3.3, 0.8) for u in range(t)]

    def at(self, arr, v):
        i = int(v) % self.t
        f = v - int(v)
        return arr[i] * (1 - f) + arr[(i + 1) % self.t] * f


def _shape_tile(mask, ed, platform=None):
    """Material per supersampled pixel for one tile: 0 empty, 1 rock, 2 grass; plus a shade per pixel"""
    t = ed.t
    P = t * SS
    top_open = not mask & N
    right_open, bottom_open, left_open = not mask & E, not mask & S, not mask & W
    mat = bytearray(P * P)
    shade = [1.0] * (P * P)
    rr_top, rr_bot = 8.0, 9.5
    for j in range(P):
        y = (j + 0.5) / SS
        for i in range(P):
            x = (i + 0.5) / SS
            top_y = ed.at(ed.top, x)
            left_x = ed.at(ed.side, y)
            right_x = t - ed.at(ed.side, y + 7)
            bot_y = t - ed.at(ed.bottom, x)
            if platform is not None:
                bot_y = 18.5 + 2.5 * abs(math.sin(x * 0.45)) - (5.5 if (platform in ('left', 'single') and x < 7) or
                                                                 (platform in ('right', 'single') and x > t - 8) else 0)
                bottom_open = True
            rock = True
            if top_open and y < top_y:
                rock = False
            if bottom_open and y > bot_y:
                rock = False
            if left_open and x < left_x:
                rock = False
            if right_open and x > right_x:
                rock = False
            # Rounded outer corners
            for opened, cx, cy, r in ((top_open and left_open, 3.5 + rr_top, 5.5 + rr_top, rr_top),
                                      (top_open and right_open, t - 3.5 - rr_top, 5.5 + rr_top, rr_top),
                                      (bottom_open and left_open, 3.5 + rr_bot, t - 6 - rr_bot, rr_bot),
                                      (bottom_open and right_open, t - 3.5 - rr_bot, t - 6 - rr_bot, rr_bot)):
                if opened and (x < cx if cx < t / 2 else x > cx) and (y < cy if cy < t / 2 else y > cy) \
                        and math.hypot(x - cx, y - cy) > r:
                    rock = False
            # Inside corners: a notch where the diagonal neighbour is missing
            for diag, a, b, cx, cy in ((NE, N, E, t, 0), (SE, S, E, t, t), (SW, S, W, 0, t), (NW, N, W, 0, 0)):
                if mask & a and mask & b and not mask & diag and math.hypot(x - cx, y - cy) < 6.0:
                    rock = False
            grass = False
            if top_open:
                lo = top_y - ed.at(ed.blade, x)
                hi = top_y + ed.at(ed.band, x)
                gl = (left_x - 2.0) if left_open else -1.0
                gr = (right_x + 2.0) if right_open else t + 1.0
                if lo <= y <= hi and gl <= x <= gr:
                    grass = True
                    # The cap's own rounded corners, smaller than the rock's: it overhangs
                    for opened, cx in ((left_open, gl + 4.0), (right_open, gr - 4.0)):
                        if opened and (x < cx if cx < t / 2 else x > cx):
                            if math.hypot((x - cx), max(0.0, top_y + 1.0 - y) * 0.0 + (y - (top_y + 4.0) if y > top_y + 4.0 else 0)) > 4.0 + 0.5:
                                grass = False
                if platform is not None and y > hi:
                    grass = False
            k = j * P + i
            if grass:
                mat[k] = 2
                shade[k] = 1.05 - 0.25 * max(0.0, (y - top_y)) / max(1.0, ed.at(ed.band, x))
            elif rock:
                mat[k] = 1
                s = 1.0
                if top_open:
                    under = y - (top_y + ed.at(ed.band, x))
                    if 0 <= under < 2.5:
                        s *= 0.72 + 0.11 * under          # the grass cap's shadow on the rock
                if bottom_open:
                    s *= 0.62 + 0.38 * min(1.0, max(0.0, bot_y - y) / 6.0)
                if left_open:
                    s *= 0.8 + 0.2 * min(1.0, max(0.0, x - left_x) / 4.0)
                if right_open:
                    s *= 0.8 + 0.2 * min(1.0, max(0.0, right_x - x) / 4.0)
                shade[k] = s
    return mat, shade


def _ink(mat, mask, t, width):
    """Ink = shape pixels within `width` 1x px of open space (outside the tile counts as solid where a neighbour is)"""
    P = t * SS
    steps = max(1, round(width * SS))

    def outside_solid(i, j):
        dx = -1 if i < 0 else (1 if i >= P else 0)
        dy = -1 if j < 0 else (1 if j >= P else 0)
        bit = {(0, -1): N, (1, -1): NE, (1, 0): E, (1, 1): SE, (0, 1): S, (-1, 1): SW, (-1, 0): W, (-1, -1): NW}[(dx, dy)]
        return bool(mask & bit)

    # Distance (in 4-neighbour steps) from open space, out to `steps`
    pad = steps + 1
    Q = P + 2 * pad
    open_ = bytearray(Q * Q)
    for j in range(-pad, P + pad):
        for i in range(-pad, P + pad):
            inside = 0 <= i < P and 0 <= j < P
            solid = mat[j * P + i] != 0 if inside else outside_solid(i, j)
            open_[(j + pad) * Q + (i + pad)] = 0 if solid else 1
    frontier = open_
    near = bytearray(open_)
    for _ in range(steps):
        grown = bytearray(near)
        for j in range(1, Q - 1):
            row = j * Q
            for i in range(1, Q - 1):
                k = row + i
                if not near[k] and (near[k - 1] or near[k + 1] or near[k - Q] or near[k + Q]):
                    grown[k] = 1
        near = grown
    ink = bytearray(P * P)
    for j in range(P):
        for i in range(P):
            if mat[j * P + i] and near[(j + pad) * Q + (i + pad)]:
                ink[j * P + i] = 1
    return ink


def _encode(mat, shade, ink, t):
    """Shrink 4x to one tile: R rock, G grass, B shading, A coverage (what's left of A is ink)"""
    P = t * SS
    img = Image.new('RGBA', (t, t), (0, 0, 0, 0))
    px = img.load()
    n = SS * SS
    for y in range(t):
        for x in range(t):
            cov = rock = grass = 0
            sh = 0.0
            for dj in range(SS):
                base = (y * SS + dj) * P + x * SS
                for di in range(SS):
                    k = base + di
                    m = mat[k]
                    if m:
                        cov += 1
                        sh += shade[k]
                        if not ink[k]:
                            if m == 1:
                                rock += 1
                            else:
                                grass += 1
            if cov:
                px[x, y] = (round(255 * rock / n), round(255 * grass / n), min(255, round(255 * sh / cov / 1.1)),
                            round(255 * cov / n))
    return img


def _deco_bridge(kind, plank, t):
    """A painted bamboo bridge piece: a strip of the plank texture with ink, ends rounded on open sides"""
    img = Image.new('RGBA', (t * SS, t * SS), (0, 0, 0, 0))
    tex = plank.resize((t * SS, t * SS), Image.LANCZOS)
    mask = Image.new('L', (t * SS, t * SS), 0)
    d = ImageDraw.Draw(mask)
    y0, y1 = 7 * SS, 17 * SS
    x0 = 3 * SS if kind in ('left', 'single') else -SS * 4
    x1 = (t - 3) * SS if kind in ('right', 'single') else t * SS + SS * 4
    d.rounded_rectangle((x0, y0, x1, y1), radius=4 * SS, fill=255)
    img.paste(tex, (0, 0), mask)
    inner = mask.filter(ImageFilter.MinFilter(2 * round(1.2 * SS) + 1))
    ink = ImageChops.subtract(mask, inner)
    img.paste(Image.new('RGBA', img.size, INK + (255,)), (0, 0), ink)
    return img.resize((t, t), Image.LANCZOS)


def make_tileset(args):
    t = args.tile
    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    ed = _Edges(t)
    pieces = []
    blob = {}
    for m in _all_masks():
        mat, shade = _shape_tile(m, ed)
        pieces.append((('blob', m), _encode(mat, shade, _ink(mat, m, t, args.ink), t)))
    platforms = {}
    for kind, m in (('left', E), ('mid', E | W), ('right', W), ('single', 0)):
        mat, shade = _shape_tile(m, ed, platform=kind)
        pieces.append((('platform', kind), _encode(mat, shade, _ink(mat, m, t, args.ink), t)))
    columns = 8
    rows = (len(pieces) + columns - 1) // columns
    atlas = Image.new('RGBA', (columns * t, rows * t), (0, 0, 0, 0))
    for n, ((group, key), img) in enumerate(pieces):
        x, y = n % columns, n // columns
        atlas.paste(img, (x * t, y * t))
        (blob if group == 'blob' else platforms)[str(key)] = [x, y]
    atlas.save(out_dir / f'{args.name}_terrain.png')
    px = t * TEXTURE_TILES
    Image.open(args.body).convert('RGB').resize((px, px), Image.LANCZOS).save(out_dir / f'{args.name}_rock.png')
    Image.open(args.top).convert('RGB').resize((px, px), Image.LANCZOS).save(out_dir / f'{args.name}_grass.png')
    deco = []
    if args.platform:
        plank = Image.open(args.platform).convert('RGBA')
        for kind in ('left', 'mid', 'right', 'single'):
            deco.append((f'bridge_{kind}', _deco_bridge(kind, plank, t), {'solid': True, 'one_way': True}))
    if args.anim:
        # An animated tile (water, lava) that loops in time and stacks without a seam: the texture mirrored to repeat
        # top to bottom, then each frame scrolled down a step
        tex = Image.open(args.anim).convert('RGBA').resize((t, t), Image.LANCZOS)
        loop = Image.new('RGBA', (t, t * 2))
        loop.paste(tex, (0, 0))
        loop.paste(tex.transpose(Image.FLIP_TOP_BOTTOM), (0, t))
        for f in range(args.frames):
            frame = ImageChops.offset(loop, 0, round(f * 2 * t / args.frames)).crop((0, 0, t, t))
            deco.append((f'anim_{f}', frame, {'solid': False, 'one_way': False}))
    deco_tiles = {}
    if deco:
        drow = (len(deco) + columns - 1) // columns
        datlas = Image.new('RGBA', (columns * t, drow * t), (0, 0, 0, 0))
        for n, (tid, img, info) in enumerate(deco):
            x, y = n % columns, n // columns
            datlas.paste(img, (x * t, y * t))
            deco_tiles[tid] = dict(info, x=x, y=y)
        if args.anim:
            deco_tiles['anim_0']['frames'] = args.frames
        datlas.save(out_dir / f'{args.name}_deco.png')
    layout = {'tile': t,
              'terrain': {'atlas': f'{args.name}_terrain.png', 'rock': f'{args.name}_rock.png',
                          'grass': f'{args.name}_grass.png', 'texture_px': px, 'ink': list(INK), 'blob': blob,
                          'platforms': platforms},
              'deco': {'atlas': f'{args.name}_deco.png' if deco else None, 'tiles': deco_tiles}}
    (out_dir / f'{args.name}.json').write_text(json.dumps(layout, indent=1))
    print(f'tileset {out_dir / args.name}: {len(blob)} ground pieces + {len(platforms)} platforms '
          f'({atlas.size[0]}x{atlas.size[1]} px), {len(deco)} deco tiles')
    return layout


# ==================== PREVIEW ====================
SAMPLE_MAP = """
.................................................
..###########..........#######........##....###..
..###########..........#######...............###..
..###########...........#####......====......###..
..#######.................###...............######
..#######.......................................#
..#######.............................~..........
..#######.....=====......bbbbb........~....###...
..###########.....###.................~....###...
..###########.....###......####.......~......#...
..###########.....###......####....#######...#...
.................................................
"""


def render_map(layout, here, rows, bg=None):
    """Draws an ASCII map the way the game's terrain shader does: # ground, = terrain platform, b bamboo bridge,
    ~ animated tile (frame 0), anything else empty"""
    t = layout['tile']
    ter = layout['terrain']
    atlas = Image.open(here / ter['atlas']).convert('RGBA').load()
    rock = Image.open(here / ter['rock']).convert('RGB')
    grass = Image.open(here / ter['grass']).convert('RGB')
    rpx, gpx, tp = rock.load(), grass.load(), ter['texture_px']
    deco = layout['deco']
    datlas = Image.open(here / deco['atlas']).convert('RGBA') if deco['atlas'] else None
    lines = [r for r in rows.split('\n') if r.strip()]
    h, w = len(lines), max(len(r) for r in lines)
    grid = [[(lines[y][x] if x < len(lines[y]) else '.') for x in range(w)] for y in range(h)]
    out = Image.new('RGBA', (w * t, h * t), (88, 120, 140, 255))
    if bg:
        b = Image.open(bg).convert('RGBA')
        out.paste(b.resize((w * t, round(b.size[1] * w * t / b.size[0]))), (0, 0))
    opx = out.load()
    ink = ter['ink']

    def ground(x, y):
        return 0 <= y < h and 0 <= x < w and grid[y][x] == '#'

    def paint(ax, ay, ox, oy):
        for py in range(t):
            for px_ in range(t):
                r, g, b, a = atlas[ax * t + px_, ay * t + py]
                if a == 0:
                    continue
                wx, wy = ox + px_, oy + py
                rc, gc = rpx[wx % tp, wy % tp], gpx[wx % tp, wy % tp]
                cov = a / 255.0
                rk, gk = r / 255.0, g / 255.0
                ik = max(0.0, cov - rk - gk)
                sh = b / 255.0 * 1.1
                col = [(rc[c] * rk * sh + gc[c] * gk * sh + ink[c] * ik) / cov for c in range(3)]
                under = opx[wx, wy]
                opx[wx, wy] = tuple(round(col[c] * cov + under[c] * (1 - cov)) for c in range(3)) + (255,)

    for y in range(h):
        for x in range(w):
            c = grid[y][x]
            if c == '#':
                bits = sum(bit for bit, (dx, dy) in ((N, (0, -1)), (NE, (1, -1)), (E, (1, 0)), (SE, (1, 1)),
                                                     (S, (0, 1)), (SW, (-1, 1)), (W, (-1, 0)), (NW, (-1, -1)))
                           if ground(x + dx, y + dy))
                ax, ay = ter['blob'][str(blobMask(bits))]
                paint(ax, ay, x * t, y * t)
            elif c in '=b':
                left = x > 0 and grid[y][x - 1] == c
                right = x < w - 1 and grid[y][x + 1] == c
                kind = 'mid' if left and right else 'left' if right else 'right' if left else 'single'
                if c == '=':
                    ax, ay = ter['platforms'][kind]
                    paint(ax, ay, x * t, y * t)
                elif datlas:
                    i = deco['tiles'][f'bridge_{kind}']
                    out.alpha_composite(datlas.crop((i['x'] * t, i['y'] * t, i['x'] * t + t, i['y'] * t + t)), (x * t, y * t))
            elif c == '~' and datlas and 'anim_0' in deco['tiles']:
                i = deco['tiles']['anim_0']
                out.alpha_composite(datlas.crop((i['x'] * t, i['y'] * t, i['x'] * t + t, i['y'] * t + t)), (x * t, y * t))
    return out


def make_preview(args):
    layout = json.loads(Path(args.tiles).read_text())
    rows = Path(args.map).read_text() if args.map else SAMPLE_MAP
    img = render_map(layout, Path(args.tiles).parent, rows, args.bg)
    img = img.resize((img.size[0] * args.scale, img.size[1] * args.scale), Image.NEAREST)
    img.convert('RGB').save(args.out)
    print(f'preview {args.out}: {img.size[0]}x{img.size[1]} px')
    return img


# ==================== CUT-OUT ====================
def _key_white(img, thresh):
    """Alpha 0 where white touches the border (flood fill from every edge pixel that is near white)"""
    rgb = img.convert('RGB')
    w, h = rgb.size
    px = rgb.load()
    for x, y in [(x, 0) for x in range(0, w, 8)] + [(x, h - 1) for x in range(0, w, 8)] + \
                [(0, y) for y in range(0, h, 8)] + [(w - 1, y) for y in range(0, h, 8)]:
        if px[x, y] != MARK and min(px[x, y]) >= 255 - thresh:
            ImageDraw.floodfill(rgb, (x, y), MARK, thresh=thresh)
    keyed = Image.new('L', (w, h), 255)
    kpx = keyed.load()
    for y in range(h):
        for x in range(w):
            if px[x, y] == MARK:
                kpx[x, y] = 0
    keyed = keyed.filter(ImageFilter.MinFilter(3))                   # trim the 1 px white fringe
    out = img.convert('RGBA')
    out.putalpha(ImageChops.multiply(out.getchannel('A'), keyed))
    return out


def _key_outside(img, ink, grey=45):
    """Alpha 0 for the background around a figure: paper, a sticker border, a drop shadow or pencil shading. A flood
    from the image's border through every pixel that is lighter than `ink` (0-255 brightness) AND greyish (its
    channels within `grey` of each other); the outline and any coloured stroke stop it, so the figure stays whole even
    where a pencil outline has gaps (a flame, a wing tip). For coloured-pencil and comic-sticker art."""
    from collections import deque
    rgb = img.convert('RGB')
    w, h = rgb.size
    px = rgb.load()
    light = bytearray(w * h)
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]
            light[y * w + x] = 1 if (r * 299 + g * 587 + b * 114) // 1000 > ink and max(r, g, b) - min(r, g, b) < grey else 0
    outside = bytearray(w * h)
    queue = deque()
    for x in range(w):
        for y in (0, h - 1):
            if light[y * w + x] and not outside[y * w + x]:
                outside[y * w + x] = 1
                queue.append(y * w + x)
    for y in range(h):
        for x in (0, w - 1):
            if light[y * w + x] and not outside[y * w + x]:
                outside[y * w + x] = 1
                queue.append(y * w + x)
    while queue:
        k = queue.popleft()
        x, y = k % w, k // w
        for n in ((k - 1) if x > 0 else -1, (k + 1) if x < w - 1 else -1, (k - w) if y > 0 else -1, (k + w) if y < h - 1 else -1):
            if n >= 0 and light[n] and not outside[n]:
                outside[n] = 1
                queue.append(n)
    keyed = Image.frombytes('L', (w, h), bytes(0 if o else 255 for o in outside))
    keyed = keyed.filter(ImageFilter.MinFilter(3))                   # trim the 1 px light fringe
    out = img.convert('RGBA')
    out.putalpha(ImageChops.multiply(out.getchannel('A'), keyed))
    return out


def make_cutout(args):
    if getattr(args, 'outline', False):
        img = _key_outside(Image.open(args.input), args.ink)
    else:
        img = _key_white(Image.open(args.input), args.threshold)
    box = img.getchannel('A').getbbox()
    if box:
        img = img.crop(box)
    scale = args.height / img.size[1]
    img = img.resize((max(1, round(img.size[0] * scale)), args.height), Image.LANCZOS)
    Path(args.out).parent.mkdir(parents=True, exist_ok=True)
    img.save(args.out)
    print(f'cutout {args.out}: {img.size[0]}x{img.size[1]} px')
    return img


# ==================== PARALLAX LAYER ====================
def _key_all_white(img, thresh):
    """Alpha 0 on every near-white pixel, connected to the border or not: a layer's sky can sit inside an arch"""
    rgb = img.convert('RGB')
    keyed = rgb.point(lambda v: 255 if v < 255 - thresh else 0).convert('L')       # per channel, then any dark one
    r, g, b = rgb.point(lambda v: 255 if v < 255 - thresh else 0).split()
    keyed = ImageChops.lighter(ImageChops.lighter(r, g), b).filter(ImageFilter.MinFilter(3))
    out = img.convert('RGBA')
    out.putalpha(ImageChops.multiply(out.getchannel('A'), keyed))
    return out


def make_layer(args):
    img = Image.open(args.input).convert('RGBA')
    if args.key:
        img = _key_all_white(img, args.threshold)
    scale = args.height / img.size[1]
    img = img.resize((round(img.size[0] * scale), args.height), Image.LANCZOS)
    # Mirror-repeat: the image, then itself flipped, so its right edge meets its own left edge
    wide = Image.new('RGBA', (img.size[0] * 2, img.size[1]))
    wide.paste(img, (0, 0))
    wide.paste(img.transpose(Image.FLIP_LEFT_RIGHT), (img.size[0], 0))
    Path(args.out).parent.mkdir(parents=True, exist_ok=True)
    wide.save(args.out)
    print(f'layer {args.out}: {wide.size[0]}x{wide.size[1]} px, repeats seamlessly')
    return wide


# ==================== SELF-CHECK ====================
def selftest():
    assert len(_all_masks()) == 47, 'the standard 47-piece set'
    assert blobMask(N | E | NE) == N | E | NE and blobMask(N | NE) == N, 'a corner counts only with both sides'
    ed = _Edges(32)
    assert abs(ed.at(ed.top, 0.0) - ed.at(ed.top, 32.0)) < 1e-9, 'edges repeat every tile, so they join'
    with tempfile.TemporaryDirectory() as d:
        d = Path(d)
        for name, colour in (('rock', (120, 120, 130)), ('moss', (60, 160, 60)), ('plank', (180, 150, 90)),
                             ('water', (60, 120, 200))):
            tex = Image.new('RGB', (256, 256), colour)
            ImageDraw.Draw(tex).ellipse((40, 40, 120, 120), fill=(colour[0] // 2, colour[1] // 2, colour[2] // 2))
            tex.save(d / f'{name}.png')
        layout = make_tileset(argparse.Namespace(body=d / 'rock.png', top=d / 'moss.png', platform=d / 'plank.png',
                                                 anim=d / 'water.png', frames=4, tile=32, ink=1.2, out=d / 'tiles',
                                                 name='cave'))
        ter = layout['terrain']
        assert len(ter['blob']) == 47 and len(ter['platforms']) == 4
        assert layout['deco']['tiles']['bridge_mid']['one_way'] and layout['deco']['tiles']['anim_0']['frames'] == 4
        with Image.open(d / 'tiles' / ter['atlas']) as a:
            atlas = a.convert('RGBA')

        def piece(m):
            x, y = ter['blob'][str(m)]
            return atlas.crop((x * 32, y * 32, x * 32 + 32, y * 32 + 32))
        inner = piece(255)
        assert inner.getpixel((16, 16)) [0] == 255 and inner.getpixel((0, 0))[3] == 255, 'an interior tile is all rock'
        lone = piece(0)
        assert lone.getpixel((0, 31))[3] == 0 and lone.getpixel((16, 18))[3] == 255, 'corners open, middle ground'
        assert lone.getpixel((16, 9))[1] > 128, 'grass on an open top'
        mid = lone.getpixel((16, 18))
        assert mid[0] > 200, 'rock in the middle'
        notch = piece(N | E | S | W | SE | SW | NW)                    # every side solid, NE missing
        assert notch.getpixel((31, 0))[3] == 0 and notch.getpixel((0, 0))[3] == 255, 'a notch only at the inside corner'
        edge = notch.getpixel((26, 3))
        assert edge[3] > 0 and edge[0] + edge[1] < edge[3], 'ink around the notch'
        img = render_map(layout, d / 'tiles', SAMPLE_MAP)
        assert img.size[0] > 0
        # A dark ring on white with white inside: the outside goes clear, the inside stays white
        art = Image.new('RGB', (200, 200), (255, 255, 255))
        ImageDraw.Draw(art).ellipse((40, 40, 160, 160), outline=(20, 20, 20), width=10)
        art.save(d / 'ring.png')
        cut = make_cutout(argparse.Namespace(input=d / 'ring.png', out=str(d / 'ring_cut.png'), height=60,
                                             threshold=24))
        assert cut.size[1] == 60
        assert cut.getpixel((0, 0))[3] == 0, 'outside white is clear'
        assert cut.getpixel((cut.size[0] // 2, 30))[3] == 255, 'white inside the outline stays'
        # A sticker: a dark ring, a white border outside it, then a grey drop shadow, on white
        st = Image.new('RGB', (200, 200), (255, 255, 255))
        sd = ImageDraw.Draw(st)
        sd.ellipse((30, 36, 170, 176), fill=(190, 195, 210))           # drop shadow
        sd.ellipse((24, 24, 176, 176), fill=(255, 255, 255))           # sticker border
        sd.ellipse((40, 40, 160, 160), fill=(90, 200, 90), outline=(10, 10, 10), width=8)
        st.save(d / 'sticker.png')
        cut = make_cutout(argparse.Namespace(input=d / 'sticker.png', out=str(d / 'sticker_cut.png'), height=120,
                                             threshold=24, outline=True, ink=90))
        assert cut.size[0] <= 122, 'trimmed to the outline: border and shadow gone'
        assert cut.getpixel((60, 60))[3] == 255 and cut.getpixel((60, 60))[1] > 150, 'the inside stays'
        layer = make_layer(argparse.Namespace(input=d / 'ring.png', out=str(d / 'layer.png'), height=100, key=False,
                                              threshold=24))
        assert layer.size == (200, 100)
        assert layer.getpixel((0, 50)) == layer.getpixel((199, 50)), 'the seam matches'
        keyed = make_layer(argparse.Namespace(input=d / 'ring.png', out=str(d / 'layer_k.png'), height=100, key=True,
                                              threshold=24))
        assert keyed.getpixel((50, 50))[3] == 0, 'a layer keys white walled in by the art too'
    print('selftest ok')


def main():
    if '--selftest' in sys.argv:
        selftest()
        return
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest='job', required=True)
    ts = sub.add_parser('tileset')
    ts.add_argument('--body', required=True)
    ts.add_argument('--top', required=True)
    ts.add_argument('--platform')
    ts.add_argument('--anim')
    ts.add_argument('--frames', type=int, default=4)
    ts.add_argument('--tile', type=int, default=32)
    ts.add_argument('--ink', type=float, default=1.2, help='outline width in pixels')
    ts.add_argument('--out', required=True)
    ts.add_argument('--name', default='tiles')
    pv = sub.add_parser('preview')
    pv.add_argument('--tiles', required=True)
    pv.add_argument('--out', required=True)
    pv.add_argument('--map')
    pv.add_argument('--bg')
    pv.add_argument('--scale', type=int, default=2)
    co = sub.add_parser('cutout')
    co.add_argument('--in', dest='input', required=True)
    co.add_argument('--out', required=True)
    co.add_argument('--height', type=int, default=96)
    co.add_argument('--threshold', type=int, default=24)
    co.add_argument('--outline', action='store_true',
                    help='remove everything outside a bold dark outline (sticker borders, drop shadows)')
    co.add_argument('--ink', type=int, default=90, help='with --outline: how dark the outline is (0-255)')
    la = sub.add_parser('layer')
    la.add_argument('--in', dest='input', required=True)
    la.add_argument('--out', required=True)
    la.add_argument('--height', type=int, default=540)
    la.add_argument('--key', action='store_true')
    la.add_argument('--threshold', type=int, default=24)
    args = ap.parse_args()
    {'tileset': make_tileset, 'preview': make_preview, 'cutout': make_cutout, 'layer': make_layer}[args.job](args)


if __name__ == '__main__':
    main()
