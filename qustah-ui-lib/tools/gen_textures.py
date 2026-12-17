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
for drawn in (seigaiha, petals):
    files[drawn.__name__] = png(drawn())
body = ["-- Generated by tools/gen_textures.py: the background texture tiles as PNG files (see textures.lua).", "return {"]
for name, data in files.items():
    body.append(f"    {name} = {lua_string(data)},")
body.append("}")
(ROOT / "src" / "textures_data.lua").write_text("\n".join(body) + "\n")
for name, data in files.items():
    print(name, len(data), "bytes")
