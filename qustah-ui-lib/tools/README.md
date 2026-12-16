# Tools

| File | What |
|---|---|
| `gen_filled_sheet.py` | Builds the Qustah icon sheet (`qustah/icons/qustah-vNN-1.png` + `src/icons_qustah.lua`) in the filled style: `python3 tools/gen_filled_sheet.py --iconify DIR --version N` |
| `qustah_icons.json` | Which icon each name uses: `"solar:name"`, `"mdi:name"`, `"fill:solar:name"` (filled silhouette), `"mirror:mdi:name"` (flipped) |
| `qustah_drawn.json` | Hand-drawn per-size overrides (they win over the mapping) |
| `qustah_picks.json` | Choices made by eye between the generator's candidates per icon and size, plus single-pixel edits |
| `preview_icons.py` | Draws card headers / buttons with icons in the same style, to compare picks: `python3 tools/preview_icons.py spec.json out.png [--iconify DIR]` |
| `gen_lucide.py`, `gen_sheet.py` | The Lucide icon manifest and the outline sheet |
| `gen_textures.py` | `src/textures_data.lua`: the background texture tiles |
| `gen_words.py` | A script's fixed words (name, version, tags) drawn as one picture, for `Lib.Words.Use` |
| `lint.sh` | Syntax check of the sources |

The icons come from the open Iconify sets: `npm install @iconify-json/solar @iconify-json/mdi`, then point `--iconify`
at a folder with their `icons.json` files saved as `solar.json` and `mdi.json` (default `/tmp/iconify/sets`).
