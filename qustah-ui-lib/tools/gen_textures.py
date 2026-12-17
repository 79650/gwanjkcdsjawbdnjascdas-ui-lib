"""Builds src/textures_data.lua: the background texture tiles (white on transparent, drawn at 2x) as Lua strings.

    python3 tools/gen_textures.py
"""
import io
import math
import pathlib
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent


def png(image):
    out = io.BytesIO()
    image.save(out, "PNG", optimize=True)
    return out.getvalue()


def tile(size, alpha_at):
    image = Image.new("LA", (size, size))
    image.putdata([(255, max(0, min(255, round(alpha_at(x + 0.5, y + 0.5) * 255)))) for y in range(size) for x in range(size)])
    return image


def dots():  # one soft dot in the middle of a 28 px tile (shown at 14)
    return tile(28, lambda x, y: max(0.0, min(1.0, 2.4 - math.hypot(x - 14, y - 14))))


def lines():  # a 2 px diagonal across a 24 px tile (shown at 12); it runs on into the next tile
    def alpha(x, y):
        k = (x + y) % 24  # the line runs through the tile's corners: x + y = 0 (mod 24)
        distance = min(k, 24 - k) / math.sqrt(2)
        return max(0.0, min(1.0, 1.5 - distance))
    return tile(24, alpha)


def grid():  # a 2 px line along the top and the left edge of a 48 px tile (shown at 24)
    return tile(48, lambda x, y: 1.0 if x < 2 or y < 2 else 0.0)


def tile2(width, height, alpha_at):
    image = Image.new("LA", (width, height))
    image.putdata([(255, max(0, min(255, round(alpha_at(x + 0.5, y + 0.5) * 255)))) for y in range(height) for x in range(width)])
    return image


def line(distance, width=1.4):  # alpha of a line `width` px wide (at 2x) from its distance
    return max(0.0, min(1.0, width - distance))


def checker():  # two filled squares of a 32 px tile (shown at 16)
    return tile(32, lambda x, y: 1.0 if (x < 16) != (y < 16) else 0.0)


def zigzag():  # a zigzag line across a 24 x 16 tile (shown at 12 x 8)
    def alpha(x, y):
        target = 4 + (x % 24 if x % 24 < 12 else 24 - x % 24) * 8 / 12
        return line(abs(y - target) / math.hypot(1, 8 / 12))
    return tile2(24, 16, alpha)


def topo():  # height lines of a soft landscape on a 320 px tile (shown at 160), seamless: every wave fits the tile
    size = 320
    waves = [(1, 0, 0.9, 0.3), (0, 1, 0.8, 1.7), (1, 1, 0.6, 2.4), (2, -1, 0.45, 0.9), (1, 2, 0.35, 4.1), (3, 1, 0.2, 5.3)]

    def height(x, y):
        return sum(a * math.cos(2 * math.pi * (kx * x + ky * y) / size + phase) for kx, ky, a, phase in waves)

    step = 0.42  # height between two lines

    def alpha(x, y):
        h = height(x, y)
        gx = (height(x + 0.5, y) - height(x - 0.5, y))
        gy = (height(x, y + 0.5) - height(x, y - 0.5))
        slope = max(math.hypot(gx, gy), 1e-4)
        k = (h / step) % 1.0
        return round(line(min(k, 1 - k) * step / slope, 1.3) * 8) / 8  # (8 shades: a much smaller file)
    return tile(size, alpha)


def contour_tile(size, height, step, width):
    """A tile of the lines where `height` crosses a whole step, `width` px wide whatever the slope, in 8 shades."""
    def alpha(x, y):
        h = height(x, y)
        gx = height(x + 0.5, y) - height(x - 0.5, y)
        gy = height(x, y + 0.5) - height(x, y - 0.5)
        k = (h / step) % 1.0
        return round(line(min(k, 1 - k) * step / max(math.hypot(gx, gy), 1e-4), width) * 8) / 8
    return tile(size, alpha)


def dunes():  # rippled sand on a 320 px tile (shown at 160): 12 lines down the tile, bent by waves that fit it
    size = 320
    tau = 2 * math.pi
    return contour_tile(size, lambda x, y: 12 * y / size + 0.9 * math.sin(tau * x / size)
                        + 0.35 * math.sin(tau * (x + 2 * y) / size + 1.3), 1.0, 1.3)


def marble():  # slanted veins on a 320 px tile (shown at 160): 9 lines across, twisted by waves that fit it
    size = 320
    tau = 2 * math.pi
    return contour_tile(size, lambda x, y: 9 * (x + y) / size
                        + 1.6 * math.sin(tau * y / size + 1.1 * math.sin(tau * x / size)) + 0.4 * math.sin(tau * 2 * x / size), 1.0, 1.2)


def ripples():  # rings from three points that meet and cross on a 320 px tile (shown at 160); distances wrap, so it is seamless
    size = 320
    tau = 2 * math.pi
    centers = [(60, 80), (230, 150), (130, 260)]

    def height(x, y):
        total = 0.0
        for cx, cy in centers:
            dx, dy = abs(x - cx), abs(y - cy)
            total += math.cos(tau * math.hypot(min(dx, size - dx), min(dy, size - dy)) / 80)
        return 0.8 * total
    return contour_tile(size, height, 1.0, 1.2)


# ---- numpy-drawn tiles: each pattern is a function of (x, y) in its own units that repeats every (period_w, period_h);
# the tile samples one period at `width` x `height` px (2x the shown size), so its edges meet the next tile seamlessly
def np_tile(width, height, period_w, period_h, alpha_fn, shades=8):
    import numpy as np
    y, x = np.mgrid[0:height, 0:width].astype(np.float64) + 0.5
    a = np.clip(alpha_fn(x * period_w / width, y * period_h / height), 0, 1)
    if shades:
        a = np.round(a * shades) / shades
    image = Image.new("LA", (width, height))
    image.putdata([(255, int(v)) for v in (a * 255).round().astype(int).ravel()])
    return image


def np_line(distance, width=1.4):
    import numpy as np
    return np.clip(width - distance, 0, 1)


def hex_cells(x, y, r):  # the nearest pointy-top hex centre (axial rounding) -> (x, y) from it
    import numpy as np
    cx = (math.sqrt(3) / 3 * x - y / 3) / r
    cz = (2 / 3 * y) / r
    cy = -cx - cz
    rx, ry, rz = np.round(cx), np.round(cy), np.round(cz)
    dx, dy, dz = abs(rx - cx), abs(ry - cy), abs(rz - cz)
    m1 = (dx > dy) & (dx > dz)
    rx[m1] = -ry[m1] - rz[m1]
    m2 = ~m1 & (dy > dz)
    ry[m2] = -rx[m2] - rz[m2]
    m3 = ~m1 & ~m2
    rz[m3] = -rx[m3] - ry[m3]
    return x - r * math.sqrt(3) * (rx + rz / 2), y - r * 1.5 * rz


def hex_edge(lx, ly, r, width=1.6):
    import numpy as np
    a = r * math.sqrt(3) / 2
    return np_line(np.abs(a - np.maximum(np.abs(lx), np.abs(lx) * 0.5 + np.abs(ly) * math.sqrt(3) / 2)), width)


def hexes():  # honeycomb outlines (r 26): 46 x 78 tile (shown at 23 x 39)
    r = 26
    return np_tile(46, 78, r * math.sqrt(3), 3 * r, lambda x, y: hex_edge(*hex_cells(x, y, r), r))


def cubes():  # hexes split into three faces: isometric cubes (r 30): 52 x 90 tile (shown at 26 x 45)
    import numpy as np
    r = 30

    def alpha(x, y):
        lx, ly = hex_cells(x, y, r)
        out = hex_edge(lx, ly, r)
        for angle in (90, 210, 330):
            ux, uy = math.cos(math.radians(angle)), -math.sin(math.radians(angle))
            t = np.clip(lx * ux + ly * uy, 0, r)
            out = np.maximum(out, np_line(np.hypot(lx - t * ux, ly - t * uy), 1.4))
        return out
    return np_tile(52, 90, r * math.sqrt(3), 3 * r, alpha)


def seigaiha():  # overlapping wave arcs (radius 46), each row over the one above it: 92 x 46 tile (shown at 46 x 23)
    import numpy as np
    big = 46

    def alpha(x, y):
        step = big / 2
        out, done = np.zeros_like(x), np.zeros_like(x, bool)
        base = np.floor(y / step)
        for k in (3, 2, 1, 0):
            row = base + k
            offset = np.where(row % 2 == 1, big, 0)
            cx = np.round((x - offset) / (2 * big)) * 2 * big + offset
            cy = row * step
            d = np.hypot(x - cx, y - cy)
            inside = (d < big) & (y <= cy) & ~done
            rings = np.minimum.reduce([np.abs(d - radius) for radius in (big - 1, big * 0.72, big * 0.44, big * 0.16)])
            out[inside] = np_line(rings, 1.5)[inside]
            done |= inside
        return out
    return np_tile(92, 46, 2 * big, big, alpha)


def waves():  # wavy lines 22 apart: 90 x 22 tile (shown at 45 x 11)
    import numpy as np

    def alpha(x, y):
        t = (y + 6 * np.sin(2 * math.pi * x / 90)) % 22
        return np_line(np.minimum(t, 22 - t), 1.5)
    return np_tile(90, 22, 90, 22, alpha)


def triangles():  # a triangle grid (side 40): 40 x 70 tile (shown at 20 x 35)
    import numpy as np
    side = 40
    h = side * math.sqrt(3) / 2

    def alpha(x, y):
        out = np_line(np.minimum(y % h, h - y % h))
        for angle in (60, 120):
            c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
            t = (x * s - y * c) % h
            out = np.maximum(out, np_line(np.minimum(t, h - t)))
        return out
    return np_tile(40, 70, side, 2 * h, alpha)


def crosshatch():  # diagonal lines both ways: 28 px tile (shown at 14)
    import numpy as np

    def alpha(x, y):
        a, b = (x + y) % 28, (x - y) % 28
        return np.maximum(np_line(np.minimum(a, 28 - a) / math.sqrt(2)), np_line(np.minimum(b, 28 - b) / math.sqrt(2)))
    return np_tile(28, 28, 28, 28, alpha)


def plus():  # a small plus in the middle of a 36 px tile (shown at 18)
    import numpy as np

    def alpha(x, y):
        lx, ly = np.abs(x - 18), np.abs(y - 18)
        return (((ly < 1.2) & (lx < 6)) | ((lx < 1.2) & (ly < 6))).astype(float)
    return np_tile(36, 36, 36, 36, alpha)


def bricks():  # 56 x 24 bricks, every other row moved half a brick: 56 x 48 tile (shown at 28 x 24)
    import numpy as np

    def alpha(x, y):
        row = np.floor(y / 24)
        xx = x + np.where(row % 2 == 1, 28, 0)
        return np.maximum(np_line(np.minimum(y % 24, 24 - y % 24)), np_line(np.minimum(xx % 56, 56 - xx % 56)))
    return np_tile(56, 48, 56, 48, alpha)


def wrapped(x, y, px, py, size):  # distance parts to a point on a tile that wraps
    import numpy as np
    dx, dy = np.abs(x - px), np.abs(y - py)
    return np.minimum(dx, size - dx), np.minimum(dy, size - dy)


def stars():  # four-point sparkles scattered over a 320 px tile (shown at 160)
    import numpy as np
    import random
    rng = random.Random(7)
    size, step = 320, 64

    def alpha(x, y):
        out = np.zeros_like(x)
        for cy in range(0, size, step):
            for cx in range(0, size, step):
                dx, dy = wrapped(x, y, cx + rng.uniform(10, step - 10), cy + rng.uniform(10, step - 10), size)
                s = rng.uniform(4, 9)
                out = np.maximum(out, ((dx * dy < s * 0.9) & (dx < s * 2) & (dy < s * 2)).astype(float))
        return out
    return np_tile(size, size, size, size, alpha)


def grain():  # fine speckle: 128 px tile (shown at 64)
    import numpy as np

    def alpha(x, y):
        rng = np.random.default_rng(3)
        n = rng.random(x.shape)
        return (n > 0.9) * (0.4 + 0.6 * rng.random(x.shape))
    return np_tile(128, 128, 128, 128, alpha, shades=4)


def circles():  # a ring in the middle of a 40 px tile (shown at 20)
    import numpy as np
    return np_tile(40, 40, 40, 40, lambda x, y: np_line(np.abs(np.hypot(x - 20, y - 20) - 13), 1.5))


def diamonds():  # rhombus outlines in staggered rows: 44 x 52 tile (shown at 22 x 26)
    import numpy as np
    w, h = 44, 26.4

    def alpha(x, y):
        row = np.floor(y / h)
        lx = ((x + np.where(row % 2 == 1, w / 2, 0)) % w) - w / 2
        ly = (y % h) - h / 2
        d = np.abs(lx) / (w / 2) + np.abs(ly) / (h / 2)
        return np_line(np.abs(d - 1) * w * 0.25, 1.4)
    return np_tile(44, 52, w, 2 * h, alpha)


def chevron():  # columns of slanted lines leaning left and right in turn: 80 x 18 tile (shown at 40 x 9)
    import numpy as np

    def alpha(x, y):
        column = np.floor(x / 40)
        t = (y + np.where(column % 2 == 0, 1, -1) * (x % 40) * 0.8) % 18
        return np_line(np.minimum(t, 18 - t) * 0.78, 1.4)
    return np_tile(80, 18, 80, 18, alpha)


def rain():  # short slanted dashes in staggered rows: 18 x 68 tile (shown at 9 x 34)
    import numpy as np

    def alpha(x, y):
        row = np.floor(y / 34)
        xx = x + np.where(row % 2 == 1, 9, 0) + (y % 34) * 0.35
        return ((np.abs((xx % 18) - 9) < 1.1) & (np.abs((y % 34) - 17) < 6)).astype(float)
    return np_tile(18, 68, 18, 68, alpha)


def polka():  # dots in staggered rows: 34 x 68 tile (shown at 17 x 34)
    import numpy as np

    def alpha(x, y):
        row = np.floor(y / 34)
        lx = ((x + np.where(row % 2 == 1, 17, 0)) % 34) - 17
        return np.clip(5.5 - np.hypot(lx, (y % 34) - 17), 0, 1)
    return np_tile(34, 68, 34, 68, alpha)


def weave():  # basket weave: blocks of four lines, across and down in turn: 64 px tile (shown at 32)
    import numpy as np

    def alpha(x, y):
        across = (np.floor(x / 32) + np.floor(y / 32)) % 2 == 0
        th, tv = y % 8, x % 8
        return np.where(across, np_line(np.minimum(th, 8 - th), 1.6), np_line(np.minimum(tv, 8 - tv), 1.6))
    return np_tile(64, 64, 64, 64, alpha)


def squares():  # nested squares in a 48 px tile (shown at 24)
    import numpy as np

    def alpha(x, y):
        m = np.maximum(np.abs(x - 24), np.abs(y - 24))
        t = m % 8
        return np.where(m < 21, np_line(np.minimum(t, 8 - t), 1.2), 0)
    return np_tile(48, 48, 48, 48, alpha)


def circuit():  # traces along a grid with pads, picked at random on a 224 px tile (8 x 8 cells, shown at 112)
    import numpy as np

    def alpha(x, y):
        rng = np.random.default_rng(11)
        n, step = 8, 28
        across, down, pads = rng.random((n, n)) < 0.45, rng.random((n, n)) < 0.45, rng.random((n, n)) < 0.18
        ix, iy = (x // step).astype(int) % n, (y // step).astype(int) % n
        lx, ly = x % step, y % step
        # (a pad sits on a cell's corner: measured to the nearest corner, the ones over the edge wrap)
        px, py = np.minimum(lx, step - lx), np.minimum(ly, step - ly)
        cx, cy = (ix + (lx > step / 2)) % n, (iy + (ly > step / 2)) % n
        return ((across[iy, ix] & (ly < 1.4)) | (down[iy, ix] & (lx < 1.4))
                | (pads[cy, cx] & (np.hypot(px, py) < 3.6))).astype(float)
    return np_tile(224, 224, 224, 224, alpha)


def bamboo():  # stalks 26 wide with joints, 10 across a 260 x 320 tile (shown at 130 x 160)
    import numpy as np

    def alpha(x, y):
        rng = np.random.default_rng(5)
        count = rng.integers(3, 5, 10)  # joints down each stalk (a whole number, so it repeats down the tile)
        phase = rng.uniform(0, 320, 10)
        column = (x // 26).astype(int) % 10
        lx = x % 26
        sides = np_line(np.minimum(np.abs(lx - 3), np.abs(lx - 23)), 1.3)
        segment = 320 / count[column]
        t = (y + phase[column]) % segment
        joints = np_line(np.minimum(t, segment - t), 1.5) * ((lx > 3) & (lx < 23))
        return np.maximum(sides, joints)
    return np_tile(260, 320, 260, 320, alpha)


def petals():  # five-petal blossoms scattered over a 320 px tile (shown at 160)
    import numpy as np
    import random
    rng = random.Random(9)
    size, step = 320, 64

    def alpha(x, y):
        out = np.zeros_like(x)
        for cy in range(0, size, step):
            for cx in range(0, size, step):
                dx, dy = x - (cx + rng.uniform(12, step - 12)), y - (cy + rng.uniform(12, step - 12))
                dx, dy = (dx + size / 2) % size - size / 2, (dy + size / 2) % size - size / 2  # (wraps)
                s, turn = rng.uniform(7, 12), rng.uniform(0, 2 * math.pi)
                angle = np.arctan2(dy, dx) + turn
                edge = s * (0.55 + 0.45 * np.abs(np.cos(2.5 * angle)))
                out = np.maximum(out, np_line(np.abs(np.hypot(dx, dy) - edge), 1.3))
        return out
    return np_tile(size, size, size, size, alpha)


def lua_string(data):
    return '"' + "".join(chr(b) if 32 <= b < 127 and chr(b) not in '"\\' else f"\\{b:03d}" for b in data) + '"'


files = {"dots": png(dots()), "lines": png(lines()), "grid": png(grid()), "checker": png(checker()), "zigzag": png(zigzag()),
         "topo": png(topo()), "dunes": png(dunes()), "marble": png(marble()), "ripples": png(ripples())}
for drawn in (hexes, seigaiha, waves, triangles, crosshatch, plus, bricks, stars, grain, circles, diamonds, chevron, cubes, rain, polka, weave, squares, circuit, bamboo, petals):
    files[drawn.__name__] = png(drawn())
body = ["-- Generated by tools/gen_textures.py: the background texture tiles as PNG files (see textures.lua).", "return {"]
for name, data in files.items():
    body.append(f"    {name} = {lua_string(data)},")
body.append("}")
(ROOT / "src" / "textures_data.lua").write_text("\n".join(body) + "\n")
for name, data in files.items():
    print(name, len(data), "bytes")
