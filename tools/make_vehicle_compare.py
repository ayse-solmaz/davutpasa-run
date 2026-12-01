"""
ESKİ ve YENİ araç render'larını yan yana karşılaştıran `tools/preview/vehicle_compare.png`
dosyasını üretir (3 araç × [OLD, NEW front, NEW front_left, NEW front_right]),
alt çapa noktasını (kırmızı artı) ve perspektif `label_slot` dörtgenini (camgöbeği) işaretler.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import render_config as rc

ROOT = rc.ROOT
OLD_DIR = ROOT / "tools" / "_build" / "vehicles_old"
NEW_DIR = ROOT / "tools" / "_build" / "phase4" / "vehicles"
OUT_PATH = ROOT / "tools" / "preview" / "vehicle_compare.png"


def make_checker(w: int, h: int, cell: int = 14) -> Image.Image:
    im = Image.new("RGBA", (w, h), (222, 226, 234, 255))
    dr = ImageDraw.Draw(im)
    for y in range(0, h, cell):
        for x in range(0, w, cell):
            if ((x // cell) + (y // cell)) % 2 == 1:
                dr.rectangle([x, y, x + cell - 1, y + cell - 1], fill=(198, 204, 214, 255))
    return im


def snap_vehicles() -> dict[str, Any]:
    meta_path = NEW_DIR / "vehicles_meta.json"
    meta: dict[str, Any] = json.loads(meta_path.read_text(encoding="utf-8"))
    for key, info in meta.items():
        png = NEW_DIR / f"{key}.png"
        if not png.exists():
            continue
        dy = rc.snap_bottom_to_canvas(png, pad_px=rc.BOTTOM_PAD_PX)
        if dy != 0:
            slot = info["label_slot"]
            slot["y"] += dy
            if "corners" in slot:
                slot["corners"] = [[cx, cy + dy] for cx, cy in slot["corners"]]
    meta_path.write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")
    return meta


def main() -> None:
    meta = snap_vehicles()

    rows_spec = [
        ("veh_bus_41at", "41AT City Bus"),
        ("veh_bus_ring", "YTU Ring Shuttle"),
        ("veh_metro_m1a", "M1A Metro Train"),
    ]
    col_labels = ["OLD (Ortho)", "NEW front (0 deg)", "NEW front_left (-15 deg)", "NEW front_right (+15 deg)"]

    cols = 4
    cell_w, cell_h = 280, 316
    box_s = 256
    pad = 16
    header_h = 54
    sheet_w = cols * cell_w + (cols + 1) * pad
    sheet_h = header_h + len(rows_spec) * cell_h + (len(rows_spec) + 1) * pad

    sheet = Image.new("RGBA", (sheet_w, sheet_h), (24, 28, 36, 255))
    draw = ImageDraw.Draw(sheet)
    draw.text(
        (pad, 16),
        "Davutpasa Run - Vehicle Volume Upgrade (OLD Ortho vs NEW 30deg Perspective + 3-Point Light + Side Lanes) | Red = anchor, Cyan = label_slot",
        fill=(242, 246, 252, 255),
    )
    checker = make_checker(box_s, box_s)

    for r, (base, title) in enumerate(rows_spec):
        cards = [
            (f"{base}_front (OLD)", OLD_DIR / f"{base}_front.png", None, False),
            (f"{base}_front", NEW_DIR / f"{base}_front.png", meta.get(f"{base}_front"), True),
            (f"{base}_front_left", NEW_DIR / f"{base}_front_left.png", meta.get(f"{base}_front_left"), True),
            (f"{base}_front_right", NEW_DIR / f"{base}_front_right.png", meta.get(f"{base}_front_right"), True),
        ]
        for c, (label, png_path, info, is_new) in enumerate(cards):
            x0 = pad + c * (cell_w + pad)
            y0 = header_h + pad + r * (cell_h + pad)
            border_col = (72, 198, 132, 255) if is_new else (228, 132, 74, 255)
            draw.rounded_rectangle(
                [x0, y0, x0 + cell_w, y0 + cell_h],
                radius=10,
                fill=(36, 42, 54, 255),
                outline=border_col,
                width=3,
            )

            bx = x0 + (cell_w - box_s) // 2
            by = y0 + 10
            sheet.paste(checker, (bx, by))

            if png_path.exists():
                src = Image.open(png_path).convert("RGBA")
                sw, sh = src.size
                thumb = src.resize((box_s, box_s), Image.Resampling.LANCZOS)
                sheet.alpha_composite(thumb, (bx, by))

                # Alt-orta çapa işareti
                ax, ay = bx + box_s // 2, by + box_s - 2
                draw.line([(ax - 8, ay), (ax + 8, ay)], fill=(240, 56, 68, 255), width=2)
                draw.line([(ax, ay - 8), (ax, ay + 8)], fill=(240, 56, 68, 255), width=2)
                draw.ellipse([ax - 3, ay - 3, ax + 3, ay + 3], fill=(240, 56, 68, 255))

                # Perspektif 4-köşe label_slot çizimi
                if info and "label_slot" in info:
                    slot = info["label_slot"]
                    scale = box_s / sw
                    if "corners" in slot:
                        pts = [(bx + cx * scale, by + cy * scale) for cx, cy in slot["corners"]]
                        draw.polygon(pts, outline=(56, 228, 240, 255), width=2)
                    else:
                        lx0 = bx + slot["x"] * scale
                        ly0 = by + slot["y"] * scale
                        lx1 = bx + (slot["x"] + slot["w"]) * scale
                        ly1 = by + (slot["y"] + slot["h"]) * scale
                        draw.rectangle([lx0, ly0, lx1, ly1], outline=(56, 228, 240, 255), width=2)

            draw.text((x0 + 10, y0 + box_s + 16), label, fill=(242, 246, 252, 255))
            sub = col_labels[c]
            if info:
                sub = f"{info['triangles']} tris | {col_labels[c]}"
            draw.text((x0 + 10, y0 + box_s + 34), sub, fill=border_col)

    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT_PATH, format="PNG", optimize=True)
    print(f"[COMPARE] Wrote {OUT_PATH} ({sheet_w}x{sheet_h})")


if __name__ == "__main__":
    main()
