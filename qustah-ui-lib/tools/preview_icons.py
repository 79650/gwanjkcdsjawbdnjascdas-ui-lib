"""Icon preview: draws card headers / buttons with icons in the Qustah filled style, for picking icons.

    python3 tools/preview_icons.py <spec.json> <out.png> [--iconify DIR]

spec.json: [[label, "card" | "button", [refs]], ...]; a ref is "sheet:<name>" (an icon already on the sheet) or an
Iconify icon ("mdi:name", "solar:name", "fill:solar:name", "mirror:mdi:name"). The Iconify sets (solar.json,
mdi.json) come from npm (@iconify-json/solar, @iconify-json/mdi); default DIR /tmp/iconify/sets.
"""
import os, sys, re, json
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gen_filled_sheet as G
from PIL import Image, ImageDraw, ImageFont
import numpy as np
ROOT = os.path.dirname(HERE)
# (label, kind, items): kind "card" = card header, "button" = button with icon
args = [a for a in sys.argv[1:]]
ICONIFY = "/tmp/iconify/sets"
if "--iconify" in args:
    i = args.index("--iconify")
    ICONIFY = args[i + 1]
    del args[i:i + 2]
rows = json.loads(open(args[0]).read())
OUT = args[1]
S = 16
# sheet pixels
man = open(ROOT + "/src/icons_qustah.lua").read()
names = re.search(r'Names = "([^"]*)"', man).group(1).split(",")
sizes = {int(a): (int(b), int(c), int(d)) for a, b, c, d in re.findall(r'\[(\d+)\] = \{ (\d+), (\d+), (\d+) \}', man)}
files = re.search(r'Files = \{ "([^"]+)"', man).group(1)
sheet = np.asarray(Image.open(ROOT + "/../qustah/icons/" + files))[..., 3] > 127
p, y0, cols = sizes[S]
def fromsheet(k):
    i = names.index(k); pitch = S + 2
    x, y = (i % cols) * pitch + 1, y0 + (i // cols) * pitch + 1
    return sheet[y:y + S, x:x + S]
mapping = json.load(open(ROOT + "/tools/qustah_icons.json"))
onsheet = {mapping[k] for k in names if isinstance(mapping.get(k), str)}
sets = G.load_sets(ICONIFY)
refs = sorted({r for _, _, it in rows for r in it if not r.startswith("sheet:")})
base = {r: r.split(":", 1)[1] if r.startswith("mirror:") else r for r in refs}
srcs = G.render_all({r: G.svg_of(sets, b) for r, b in base.items()})
for r in refs:
    if r.startswith("mirror:"): srcs[r] = srcs[r].transpose(Image.FLIP_LEFT_RIGHT)
px = {}
for r in refs:
    c, sym = G.draw_candidates(srcs[r], S)
    px[r] = c[G.choose(c, sym, None)][0]
for _, _, it in rows:
    for r in it:
        if r.startswith("sheet:"): px[r] = fromsheet(r[6:])
SC = 2
font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 12 * SC)
bfont = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 11 * SC)
small = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 10 * SC)
TW, TH, GAP, NC = 170 * SC, 32 * SC, 8 * SC, 4
nrows = sum((len(it) + NC - 1) // NC for _, _, it in rows)
W = 120 * SC + NC * (TW + GAP)
H = 14 * SC + nrows * (TH + 22 * SC) + len(rows) * 8 * SC
img = Image.new("RGB", (W, H), (20, 20, 22)); d = ImageDraw.Draw(img)
def icon(m, ix, iy, col=(220, 220, 224)):
    for yy in range(S):
        for xx in range(S):
            if m[yy, xx]: d.rectangle((ix + xx * SC, iy + yy * SC, ix + xx * SC + SC - 1, iy + yy * SC + SC - 1), fill=col)
y = 10 * SC
for label, kind, items in rows:
    d.text((10 * SC, y + TH // 2), label + ("  (buton)" if kind == "button" else ""), font=small, fill=(140, 140, 150), anchor="lm")
    for i, r in enumerate(items):
        if i and i % NC == 0: y += TH + 22 * SC
        x = 120 * SC + (i % NC) * (TW + GAP)
        cur = i == 0
        if kind == "card":
            d.rounded_rectangle((x, y, x + TW, y + TH), radius=7 * SC, fill=(28, 28, 31), outline=(62, 95, 143) if cur else (43, 43, 47), width=SC)
            icon(px[r], x + 10 * SC, y + (TH - S * SC) // 2)
            d.text((x + 10 * SC + S * SC + 8 * SC, y + TH // 2), label, font=font, fill=(230, 230, 232), anchor="lm")
            cx, cy = x + TW - 16 * SC, y + TH // 2
            d.line((cx - 4 * SC, cy - 2 * SC, cx, cy + 2 * SC, cx + 4 * SC, cy - 2 * SC), fill=(154, 154, 162), width=SC + 1)
        else:
            danger = label == "Stop"
            d.rounded_rectangle((x, y + 2 * SC, x + TW, y + TH - 2 * SC), radius=6 * SC, fill=(58, 30, 30) if danger else (37, 37, 40),
                                outline=(62, 95, 143) if cur else ((110, 50, 50) if danger else (55, 55, 60)), width=SC)
            tw = d.textlength(label, font=bfont)
            total = S * SC + 6 * SC + tw
            sx = x + (TW - total) / 2
            col = (240, 120, 120) if danger else (220, 220, 224)
            icon(px[r], int(sx), y + (TH - S * SC) // 2, col)
            d.text((sx + S * SC + 6 * SC, y + TH // 2), label, font=bfont, fill=col, anchor="lm")
        name = r[6:] if r.startswith("sheet:") else r
        tag = "şu an  " + name if cur else name + ("  · sheet'te" if r.startswith("sheet:") or r in onsheet else "  · yeni")
        d.text((x + 4 * SC, y + TH + 3 * SC), tag, font=small, fill=(120, 150, 200) if cur else (110, 110, 120))
    y += TH + 22 * SC + 8 * SC
img.save(OUT); print(img.size)
