"""Builds src/textures_data.lua: the background texture tiles (white on transparent, drawn at 2x) as Lua strings.

    python3 tools/gen_textures.py
"""
import io
import math
import pathlib
import random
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


def cross():  # both diagonals of a 24 px tile (shown at 12)
    def alpha(x, y):
        a, b = (x + y) % 24, (x - y) % 24
        return line(min(min(a, 24 - a), min(b, 24 - b)) / math.sqrt(2), 1.3)
    return tile(24, alpha)


def plus():  # a small + in the middle of a 32 px tile (shown at 16)
    return tile(32, lambda x, y: 1.0 if (abs(x - 16) < 1.2 and abs(y - 16) < 5) or (abs(y - 16) < 1.2 and abs(x - 16) < 5) else 0.0)


def grain():  # 90 random specks on a 64 px tile (shown at 32); seeded, so the file never changes
    rng = random.Random(7)
    specks = {(rng.randrange(64), rng.randrange(64)): rng.uniform(0.5, 1.0) for _ in range(90)}
    return tile(64, lambda x, y: specks.get((int(x), int(y)), 0.0))


def hexes():  # pointy-topped hexagon outlines (a honeycomb); a 30 x 52 tile (shown at 15 x 26)
    w, h = 30, 52
    inner = w / 2  # the hexagon's inradius: neighbours touch along their vertical sides
    def edge(px, py, cx, cy):
        dx, dy = abs(px - cx), abs(py - cy)
        return abs(max(dx, dx * 0.5 + dy * math.sqrt(3) / 2) - inner)
    centres = [(0, 0), (w, 0), (0, h), (w, h), (w / 2, h / 2), (w / 2, -h / 2), (w / 2, h * 1.5), (-w / 2, h / 2), (w * 1.5, h / 2)]
    return tile2(w, h, lambda x, y: line(min(edge(x, y, cx, cy) for cx, cy in centres)))


def waves():  # a sine line across a 48 x 16 tile (shown at 24 x 8)
    return tile2(48, 16, lambda x, y: line(abs(y - (8 + 3 * math.sin(x / 48 * 2 * math.pi)))))


def checker():  # two filled squares of a 32 px tile (shown at 16)
    return tile(32, lambda x, y: 1.0 if (x < 16) != (y < 16) else 0.0)


def dashes():  # two short dashes, the second shifted; a 32 x 16 tile (shown at 16 x 8)
    return tile2(32, 16, lambda x, y: 1.0 if (4 <= x < 14 and 3 <= y < 5) or (20 <= x < 30 and 11 <= y < 13) else 0.0)


def diamonds():  # a small diamond outline in a 28 px tile (shown at 14)
    return tile(28, lambda x, y: line(abs(abs(x - 14) + abs(y - 14) - 6)))


def stars():  # a few four-pointed sparkles on a 64 px tile (shown at 32)
    spots = [(14, 16, 5), (44, 40, 4), (52, 10, 3), (24, 52, 3)]
    def alpha(x, y):
        best = 0.0
        for cx, cy, r in spots:
            dx, dy = abs(x - cx), abs(y - cy)
            # thin arms along both axes that taper to the tips
            arm = max(0.0, 1 - dy / (r * 0.28 + 0.4) - dx / (r * 2.2)) if dx <= r * 2.2 else 0.0
            arm = max(arm, max(0.0, 1 - dx / (r * 0.28 + 0.4) - dy / (r * 2.2)) if dy <= r * 2.2 else 0.0)
            best = max(best, min(1.0, arm * 1.6))
        return best
    return tile(64, alpha)


def circles():  # a ring in the middle of a 32 px tile (shown at 16)
    return tile(32, lambda x, y: line(abs(math.hypot(x - 16, y - 16) - 8)))


def triangles():  # an upward triangle outline in a 32 px tile (shown at 16)
    def alpha(x, y):
        # sides: base y = 22, left and right edges from (8, 22) / (24, 22) to (16, 8)
        if y > 23.5 or y < 7.6:
            return 0.0
        left = abs((x - 8) * 14 + (y - 22) * 8) / math.hypot(14, 8)
        right = abs((x - 24) * 14 - (y - 22) * 8) / math.hypot(14, 8)
        base = abs(y - 22) if 7 <= x <= 25 else 9
        inside = 7 <= x <= 25
        return line(min(left, right, base)) if inside else 0.0
    return tile(32, alpha)


def zigzag():  # a zigzag line across a 24 x 16 tile (shown at 12 x 8)
    def alpha(x, y):
        target = 4 + (x % 24 if x % 24 < 12 else 24 - x % 24) * 8 / 12
        return line(abs(y - target) / math.hypot(1, 8 / 12))
    return tile2(24, 16, alpha)


def bricks():  # brick outlines; a 48 x 24 tile (shown at 24 x 12)
    def alpha(x, y):
        if y < 1.5 or 11.5 <= y < 13.5:
            return 1.0
        if y < 12:
            return 1.0 if x < 1.5 else 0.0
        return 1.0 if abs(x - 24) < 0.75 else 0.0
    return tile2(48, 24, alpha)


def lua_string(data):
    return '"' + "".join(chr(b) if 32 <= b < 127 and chr(b) not in '"\\' else f"\\{b:03d}" for b in data) + '"'


files = {"dots": png(dots()), "lines": png(lines()), "grid": png(grid()), "cross": png(cross()), "plus": png(plus()), "grain": png(grain()),
         "hex": png(hexes()), "waves": png(waves()), "checker": png(checker()), "dashes": png(dashes()), "diamonds": png(diamonds()),
         "stars": png(stars()), "circles": png(circles()), "triangles": png(triangles()), "zigzag": png(zigzag()), "bricks": png(bricks())}
body = ["-- Generated by tools/gen_textures.py: the background texture tiles as PNG files (see textures.lua).", "return {"]
for name, data in files.items():
    body.append(f"    {name} = {lua_string(data)},")
body.append("}")
(ROOT / "src" / "textures_data.lua").write_text("\n".join(body) + "\n")
for name, data in files.items():
    print(name, len(data), "bytes")
