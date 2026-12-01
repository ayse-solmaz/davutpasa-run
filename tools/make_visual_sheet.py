"""
Aşama D — Kapsamlı Görsel Kalite Önizleme Sheet'i (`tools/preview/visual_sheet.png`)
------------------------------------------------------------------------------------
Tek PNG üzerinde:
  1. Eski vs Yeni engeller (HIGH_BLOCK & LOW_JUMP, visible_w x visible_h etiketli)
  2. Yeni ortam öğrenci kalabalığı (crowd_01..05 + crowd_sit_01..02)
  3. 15 bölgeye özel yol kenarı dekoru (deco_*)
  4. 4 bölge için sky + skyline + ground + sidewalk şeritleri
"""

from __future__ import annotations

import json
import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
MANIFEST_PATH = ROOT / "assets" / "manifest.json"
OLD_ENV = ROOT / "tools" / "_build" / "env_old"
OUT_PATH = ROOT / "tools" / "preview" / "visual_sheet.png"


def make_checker(w: int, h: int, cell: int = 10) -> Image.Image:
    im = Image.new("RGBA", (w, h), (222, 226, 234, 255))
    dr = ImageDraw.Draw(im)
    for y in range(0, h, cell):
        for x in range(0, w, cell):
            if ((x // cell) + (y // cell)) % 2 == 1:
                dr.rectangle([x, y, x + cell - 1, y + cell - 1], fill=(198, 204, 214, 255))
    return im


def paste_fit(sheet: Image.Image, img_path: Path, bx: int, by: int, bw: int, bh: int, align_bottom: bool = True) -> None:
    if not img_path.exists():
        return
    src = Image.open(img_path).convert("RGBA")
    sw, sh = src.size
    sc = min((bw - 4) / sw, (bh - 4) / sh)
    nw, nh = max(1, int(round(sw * sc))), max(1, int(round(sh * sc)))
    thumb = src.resize((nw, nh), Image.Resampling.LANCZOS)
    tx = bx + (bw - nw) // 2
    ty = (by + bh - nh - 2) if align_bottom else (by + (bh - nh) // 2)
    sheet.alpha_composite(thumb, (tx, ty))


def main() -> None:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    by_key = {a["key"]: a for a in manifest["assets"]}

    W = 1680
    pad = 16
    H_EST = 2580
    sheet = Image.new("RGBA", (W, H_EST), (22, 26, 34, 255))
    dr = ImageDraw.Draw(sheet)

    y = 14
    dr.text((pad, y), "Davutpasa Run - Visual Overhaul Sheet (Stages A-D: Hazards Old vs New, Crowds, 15 Decors, 4 Zones Sky/Skyline/Ground/Sidewalk)", fill=(244, 248, 255, 255))
    y += 34

    # --- SECTION 1: OLD vs NEW HAZARDS ---
    dr.text((pad, y), "1. HAZARDS (OLD vs NEW) - HIGH_BLOCK (>=1.5H, red border) & LOW_JUMP (0.25-0.45H, amber border)", fill=(248, 206, 94, 255))
    y += 24
    haz_keys = [
        "env_barrier_01", "env_vending_01", "env_bookshelf_01", "env_gazebo_01", "env_tree_01", "env_railing_01", "env_crowd_large_01",
        "env_low_barrier_01", "env_cone_row_01", "env_cat_01", "env_desk_row_01", "env_study_desk_01", "env_bench_01", "env_crowd_01",
    ]
    cols = 7
    cw, ch = 224, 210
    chk_pair = make_checker(96, 154)
    for idx, key in enumerate(haz_keys):
        r, c = idx // cols, idx % cols
        x0 = pad + c * (cw + 12)
        y0 = y + r * (ch + 12)
        info = by_key[key]
        hc = info.get("hazard_class", "")
        bcol = (234, 72, 72, 255) if hc == "HIGH_BLOCK" else (246, 192, 48, 255)
        dr.rounded_rectangle([x0, y0, x0 + cw, y0 + ch], radius=8, fill=(34, 40, 52, 255), outline=bcol, width=2)
        # Left: OLD, Right: NEW
        sheet.paste(chk_pair, (x0 + 10, y0 + 10))
        sheet.paste(chk_pair, (x0 + 116, y0 + 10))
        old_p = OLD_ENV / f"{key}.png"
        if old_p.exists():
            paste_fit(sheet, old_p, x0 + 10, y0 + 10, 96, 154)
        else:
            dr.text((x0 + 36, y0 + 80), "NEW", fill=(110, 124, 144, 255))
        paste_fit(sheet, ROOT / info["path"], x0 + 116, y0 + 10, 96, 154)
        dr.text((x0 + 10, y0 + 168), key, fill=(242, 246, 252, 255))
        dr.text((x0 + 10, y0 + 186), f"{hc} | vis {info['visible_w']}x{info['visible_h']}", fill=bcol)
    y += 2 * (ch + 12) + 16

    # --- SECTION 2: AMBIENT CROWDS ---
    dr.text((pad, y), "2. AMBIENT ROADSIDE CROWDS (DECOR, front view, no outline)", fill=(138, 216, 178, 255))
    y += 24
    crowd_keys = ["crowd_01_walk_00", "crowd_02_walk_00", "crowd_03_walk_00", "crowd_04_walk_00", "crowd_05_walk_00", "crowd_sit_01", "crowd_sit_02"]
    chk_c = make_checker(110, 146)
    for idx, key in enumerate(crowd_keys):
        x0 = pad + idx * (224 + 12)
        dr.rounded_rectangle([x0, y, x0 + 224, y + 190], radius=8, fill=(34, 40, 52, 255), outline=(92, 168, 134, 255), width=2)
        sheet.paste(chk_c, (x0 + 57, y + 8))
        paste_fit(sheet, ROOT / by_key[key]["path"], x0 + 57, y + 8, 110, 146)
        dr.text((x0 + 12, y + 160), key, fill=(242, 246, 252, 255))
    y += 210

    # --- SECTION 3: 15 ROADSIDE DECORS ---
    dr.text((pad, y), "3. ZONE-SPECIFIC ROADSIDE DECORS (15 deco_*, no outline, softer palette)", fill=(138, 216, 178, 255))
    y += 24
    deco_keys = sorted(k for k in by_key if k.startswith("deco_"))
    dcols = 8
    dw, dh = 196, 196
    chk_d = make_checker(136, 146)
    for idx, key in enumerate(deco_keys):
        r, c = idx // dcols, idx % dcols
        x0 = pad + c * (dw + 10)
        y0 = y + r * (dh + 10)
        dr.rounded_rectangle([x0, y0, x0 + dw, y0 + dh], radius=8, fill=(34, 40, 52, 255), outline=(96, 146, 186, 255), width=2)
        sheet.paste(chk_d, (x0 + 30, y0 + 8))
        paste_fit(sheet, ROOT / by_key[key]["path"], x0 + 30, y0 + 8, 136, 146)
        dr.text((x0 + 10, y0 + 160), key, fill=(242, 246, 252, 255))
        dr.text((x0 + 10, y0 + 176), f"{by_key[key]['width']}x{by_key[key]['height']}", fill=(154, 186, 218, 255))
    y += math.ceil(len(deco_keys) / dcols) * (dh + 10) + 16

    # --- SECTION 4: 4 ZONES SKY + SKYLINE + GROUND + SIDEWALK ---
    dr.text((pad, y), "4. ZONE ATMOSPHERE: SKY (1024x512) + SKYLINE (1024x256) + GROUND (512x512) + SIDEWALK (512x128)", fill=(166, 206, 252, 255))
    y += 24
    zw = 398
    for z in range(1, 5):
        x0 = pad + (z - 1) * (zw + 14)
        dr.rounded_rectangle([x0, y, x0 + zw, y + 360], radius=8, fill=(34, 40, 52, 255), outline=(126, 156, 204, 255), width=2)
        # Sky + overlaid skyline
        sky = Image.open(ROOT / f"assets/images/ground/sky_zone{z}.png").convert("RGBA").resize((378, 170), Image.Resampling.LANCZOS)
        skyline = Image.open(ROOT / f"assets/images/ground/skyline_zone{z}.png").convert("RGBA").resize((378, 94), Image.Resampling.LANCZOS)
        sky.alpha_composite(skyline, (0, 170 - 94))
        sheet.paste(sky, (x0 + 10, y + 10))
        # Ground + Sidewalk
        grd = Image.open(ROOT / f"assets/images/ground/ground_zone{z}.png").convert("RGBA").resize((184, 130), Image.Resampling.LANCZOS)
        swk = Image.open(ROOT / f"assets/images/ground/sidewalk_zone{z}.png").convert("RGBA").resize((184, 60), Image.Resampling.LANCZOS)
        sheet.paste(grd, (x0 + 10, y + 190))
        sheet.paste(swk, (x0 + 204, y + 190))
        dr.text((x0 + 204, y + 260), f"Zone {z}", fill=(244, 248, 255, 255))
        dr.text((x0 + 204, y + 280), "sky + skyline", fill=(166, 206, 252, 255))
        dr.text((x0 + 204, y + 298), "ground + sidewalk", fill=(166, 206, 252, 255))

    final_h = y + 380
    sheet = sheet.crop((0, 0, W, final_h))
    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT_PATH, format="PNG", optimize=True)
    print(f"[VISUAL SHEET] Wrote {OUT_PATH} ({W}x{final_h})")


if __name__ == "__main__":
    main()
