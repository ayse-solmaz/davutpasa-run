"""
Tüm environment, ui ve ground varlıklarını etiketli ızgara (contact sheet) olarak
tools/preview/contact_sheet.png dosyasına çizer.
"""

from __future__ import annotations

import json
import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
MANIFEST_PATH = ROOT / "assets" / "manifest.json"
OUT_PATH = ROOT / "tools" / "preview" / "contact_sheet.png"


def make_checker(w: int, h: int, cell: int = 12) -> Image.Image:
    im = Image.new("RGBA", (w, h), (220, 224, 232, 255))
    dr = ImageDraw.Draw(im)
    for y in range(0, h, cell):
        for x in range(0, w, cell):
            if ((x // cell) + (y // cell)) % 2 == 1:
                dr.rectangle([x, y, x + cell - 1, y + cell - 1], fill=(196, 202, 212, 255))
    return im


def main() -> None:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    items = [
        a for a in manifest["assets"] if a["category"] in ("environment", "ui", "ground")
    ]

    cols = 6
    cell_w, cell_h = 220, 250
    img_box_w, img_box_h = 196, 184
    pad = 16
    header_h = 48

    rows = math.ceil(len(items) / cols)
    sheet_w = cols * cell_w + (cols + 1) * pad
    sheet_h = header_h + rows * cell_h + (rows + 1) * pad

    sheet = Image.new("RGBA", (sheet_w, sheet_h), (24, 28, 36, 255))
    draw = ImageDraw.Draw(sheet)
    draw.text(
        (pad, 14),
        f"Davutpasa Run - Phase 3 Contact Sheet (environment + ui + ground: {len(items)} assets)",
        fill=(240, 244, 250, 255),
    )

    checker = make_checker(img_box_w, img_box_h)

    for idx, item in enumerate(items):
        r = idx // cols
        c = idx % cols
        x0 = pad + c * (cell_w + pad)
        y0 = header_h + pad + r * (cell_h + pad)

        is_ph = item.get("placeholder", False)
        border_col = (232, 168, 56, 255) if is_ph else (68, 196, 124, 255)
        draw.rounded_rectangle(
            [x0, y0, x0 + cell_w, y0 + cell_h],
            radius=10,
            fill=(36, 42, 54, 255),
            outline=border_col,
            width=3,
        )

        bx = x0 + (cell_w - img_box_w) // 2
        by = y0 + 10
        sheet.paste(checker, (bx, by))

        src = Image.open(ROOT / item["path"]).convert("RGBA")
        sw, sh = src.size
        scale = min((img_box_w - 8) / sw, (img_box_h - 8) / sh)
        nw, nh = max(1, int(sw * scale)), max(1, int(sh * scale))
        thumb = src.resize((nw, nh), Image.Resampling.LANCZOS)
        tx = bx + (img_box_w - nw) // 2
        ty = by + (img_box_h - nh) // 2
        sheet.alpha_composite(thumb, (tx, ty))

        status = "PLACEHOLDER" if is_ph else "REAL (CC0)"
        draw.text((x0 + 10, y0 + img_box_h + 16), item["key"], fill=(242, 246, 252, 255))
        draw.text(
            (x0 + 10, y0 + img_box_h + 34),
            f"{sw}x{sh} | {status}",
            fill=border_col,
        )

    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT_PATH, format="PNG", optimize=True)
    print(f"Wrote contact sheet: {OUT_PATH} ({sheet_w}x{sheet_h})")


if __name__ == "__main__":
    main()
