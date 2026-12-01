"""
Faz 4 Pilot — Önizleme (pilot_sheet.png + char_01_run.gif) ve Atomik Dağıtım Betiği
-----------------------------------------------------------------------------------
Varsayılan çalıştırma: tools/_build/pilot/ içindeki render'lardan
  - tools/preview/pilot_sheet.png (etiketli, çapa noktası ve label_slot işaretli)
  - tools/preview/char_01_run.gif (12 fps koşu döngüsü)
dosyalarını üretir.

--deploy ile çalıştırıldığında:
  - Tüm pilot PNG'lerini tools/_build/pilot/ altından assets/ altına atomik olarak
    (geçici dosya + os.replace) taşır/kopyalar
  - assets/manifest.json'ı günceller (placeholder:false, source:"original (Blender)", label_slot)
"""

from __future__ import annotations

import argparse
import json
import math
import os
import shutil
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
BUILD_DIR = ROOT / "tools" / "_build" / "pilot"
PREVIEW_DIR = ROOT / "tools" / "preview"
ASSETS_DIR = ROOT / "assets"
MANIFEST_PATH = ASSETS_DIR / "manifest.json"

CHAR_KEYS = [
    *[f"char_01_run_{i:02d}" for i in range(8)],
    "char_01_jump_00",
    "char_01_jump_01",
    "char_01_slide_00",
    "char_01_hit_00",
    "char_01_hit_01",
    "char_01_binbin_00",
    "char_01_binbin_01",
    "char_01_portrait",
]
VEH_KEYS = ["veh_bus_41at_front"]


def make_checker(w: int, h: int, cell: int = 12) -> Image.Image:
    im = Image.new("RGBA", (w, h), (222, 226, 234, 255))
    dr = ImageDraw.Draw(im)
    for y in range(0, h, cell):
        for x in range(0, w, cell):
            if ((x // cell) + (y // cell)) % 2 == 1:
                dr.rectangle([x, y, x + cell - 1, y + cell - 1], fill=(198, 204, 214, 255))
    return im


def build_pilot_sheet() -> None:
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    meta_path = BUILD_DIR / "vehicles" / "veh_bus_41at_meta.json"
    bus_meta = json.loads(meta_path.read_text(encoding="utf-8")) if meta_path.exists() else {}
    label_slot = bus_meta.get("label_slot")

    entries: list[tuple[str, Path, str]] = []
    for k in CHAR_KEYS:
        anchor_type = "center" if k.endswith("_portrait") else "bottom_center"
        entries.append((k, BUILD_DIR / "characters" / f"{k}.png", anchor_type))
    for k in VEH_KEYS:
        entries.append((k, BUILD_DIR / "vehicles" / f"{k}.png", "bottom_center"))

    cols = 6
    cell_w, cell_h = 224, 256
    box_s = 196
    pad = 16
    header_h = 52
    rows = math.ceil(len(entries) / cols)
    sheet_w = cols * cell_w + (cols + 1) * pad
    sheet_h = header_h + rows * cell_h + (rows + 1) * pad

    sheet = Image.new("RGBA", (sheet_w, sheet_h), (24, 28, 36, 255))
    draw = ImageDraw.Draw(sheet)
    tris = bus_meta.get("triangles", "?")
    draw.text(
        (pad, 16),
        f"Davutpasa Run - Phase 4 Pilot Sheet (char_01: 16 frames + veh_bus_41at_front: {tris} tris) | Red cross = anchor, Cyan box = label_slot",
        fill=(242, 246, 252, 255),
    )

    checker = make_checker(box_s, box_s)

    for idx, (key, png_path, anchor_type) in enumerate(entries):
        r = idx // cols
        c = idx % cols
        x0 = pad + c * (cell_w + pad)
        y0 = header_h + pad + r * (cell_h + pad)

        draw.rounded_rectangle(
            [x0, y0, x0 + cell_w, y0 + cell_h],
            radius=10,
            fill=(36, 42, 54, 255),
            outline=(72, 198, 132, 255),
            width=3,
        )

        bx = x0 + (cell_w - box_s) // 2
        by = y0 + 10
        sheet.paste(checker, (bx, by))

        src = Image.open(png_path).convert("RGBA")
        sw, sh = src.size
        thumb = src.resize((box_s, box_s), Image.Resampling.LANCZOS)
        sheet.alpha_composite(thumb, (bx, by))

        # Çapa noktası işareti (kırmızı artı + nokta)
        if anchor_type == "bottom_center":
            ax = bx + box_s // 2
            ay = by + box_s - 2
        else:
            ax = bx + box_s // 2
            ay = by + box_s // 2
        draw.line([(ax - 8, ay), (ax + 8, ay)], fill=(240, 56, 68, 255), width=2)
        draw.line([(ax, ay - 8), (ax, ay + 8)], fill=(240, 56, 68, 255), width=2)
        draw.ellipse([ax - 3, ay - 3, ax + 3, ay + 3], fill=(240, 56, 68, 255))

        # Otobüs label_slot işareti (camgöbeği çerçeve)
        if key == "veh_bus_41at_front" and label_slot:
            sx = box_s / sw
            sy = box_s / sh
            lx0 = bx + int(round(label_slot["x"] * sx))
            ly0 = by + int(round(label_slot["y"] * sy))
            lx1 = bx + int(round((label_slot["x"] + label_slot["w"]) * sx))
            ly1 = by + int(round((label_slot["y"] + label_slot["h"]) * sy))
            draw.rectangle([lx0, ly0, lx1, ly1], outline=(56, 228, 240, 255), width=2)

        draw.text((x0 + 10, y0 + box_s + 16), key, fill=(242, 246, 252, 255))
        draw.text(
            (x0 + 10, y0 + box_s + 34),
            f"{sw}x{sh} | {anchor_type}",
            fill=(146, 224, 182, 255),
        )

    out_sheet = PREVIEW_DIR / "pilot_sheet.png"
    sheet.save(out_sheet, format="PNG", optimize=True)
    print(f"[PREVIEW] Wrote {out_sheet} ({sheet_w}x{sheet_h})")


def build_run_gif() -> None:
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    frames: list[Image.Image] = []
    for i in range(8):
        p = BUILD_DIR / "characters" / f"char_01_run_{i:02d}.png"
        fg = Image.open(p).convert("RGBA")
        bg = Image.new("RGBA", fg.size, (226, 232, 240, 255))
        bg.alpha_composite(fg)
        frames.append(bg.convert("P", palette=Image.Palette.ADAPTIVE))

    out_gif = PREVIEW_DIR / "char_01_run.gif"
    frames[0].save(
        out_gif,
        save_all=True,
        append_images=frames[1:],
        duration=83,  # ~12 fps
        loop=0,
        optimize=True,
    )
    print(f"[PREVIEW] Wrote {out_gif} (8 frames @ 12fps)")


def atomic_copy(src: Path, dst: Path) -> None:
    """Hedef klasörde .tmp dosyasına yazıp os.replace ile atomik taşır."""
    dst.parent.mkdir(parents=True, exist_ok=True)
    tmp = dst.with_suffix(dst.suffix + ".tmp")
    shutil.copy2(src, tmp)
    os.replace(tmp, dst)


def deploy_pilot() -> None:
    meta_path = BUILD_DIR / "vehicles" / "veh_bus_41at_meta.json"
    bus_meta = json.loads(meta_path.read_text(encoding="utf-8"))
    label_slot = bus_meta["label_slot"]

    deployed_keys: set[str] = set()
    for k in CHAR_KEYS:
        src = BUILD_DIR / "characters" / f"{k}.png"
        dst = ASSETS_DIR / "images" / "characters" / f"{k}.png"
        atomic_copy(src, dst)
        deployed_keys.add(k)

    for k in VEH_KEYS:
        src = BUILD_DIR / "vehicles" / f"{k}.png"
        dst = ASSETS_DIR / "images" / "vehicles" / f"{k}.png"
        atomic_copy(src, dst)
        deployed_keys.add(k)

    manifest: dict[str, Any] = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    manifest["phase"] = "4-pilot (Blender char_01 + veh_bus_41at_front)"
    for item in manifest["assets"]:
        key = item["key"]
        if key in deployed_keys:
            p = ROOT / item["path"]
            with Image.open(p) as im:
                item["width"], item["height"] = im.size
            item["source"] = "original (Blender)"
            item["placeholder"] = False
            if key == "veh_bus_41at_front":
                item["label_slot"] = label_slot
                item["triangles"] = bus_meta["triangles"]

    tmp_m = MANIFEST_PATH.with_suffix(".json.tmp")
    tmp_m.write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    os.replace(tmp_m, MANIFEST_PATH)
    print(f"[DEPLOY] Atomically deployed {len(deployed_keys)} pilot assets and updated manifest.json")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--deploy", action="store_true", help="Atomically deploy pilot to assets/")
    args = parser.parse_args()

    build_pilot_sheet()
    build_run_gif()
    if args.deploy:
        deploy_pilot()


if __name__ == "__main__":
    main()
