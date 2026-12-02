"""
Sevimli 3D kedi yüksek çözünürlüklü render'ını (`512x512`) 256x256 LOW_JUMP
sözleşmesine (visible_h in 49..88 px, 2 px koyu dış hat, alt boşluk <= 2 px)
uygun hale getirir, atomik taşır ve manifest.json'ı günceller.
"""

from __future__ import annotations

import json
import os
import shutil
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import render_config as rc

RAW_PNG = rc.ROOT / "tools" / "_build" / "cat_3d" / "env_cat_01_raw.png"
OUT_BUILD = rc.ROOT / "tools" / "_build" / "cat_3d" / "env_cat_01.png"
DST_PNG = rc.ROOT / "assets" / "images" / "environment" / "env_cat_01.png"
MANIFEST_PATH = rc.ROOT / "assets" / "manifest.json"


def main() -> None:
    with Image.open(RAW_PNG) as raw:
        im = raw.convert("RGBA")
        bbox = im.getbbox()
        if not bbox:
            raise RuntimeError("Empty render for env_cat_01_raw.png")
        cropped = im.crop(bbox)

    # Hedef gövde yüksekliği 80 px -> 2 px dış hat sonrası ~84 px (LOW_JUMP üst sınırı 88 px!)
    target_h = 80
    cw, ch = cropped.size
    target_w = max(1, int(round(cw * (target_h / float(ch)))))
    resized = cropped.resize((target_w, target_h), Image.Resampling.LANCZOS)

    canvas = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    px = (256 - target_w) // 2
    py = 256 - target_h - 3  # dış hat için altta 3 px pay
    canvas.alpha_composite(resized, (px, py))
    canvas.save(OUT_BUILD, format="PNG", optimize=True)

    rc.apply_dark_outline(OUT_BUILD, thickness=rc.OUTLINE_PX_256)
    rc.snap_bottom_to_canvas(OUT_BUILD, pad_px=rc.BOTTOM_PAD_PX)
    vw, vh = rc.measure_alpha_bbox(OUT_BUILD)

    # Atomik taşıma
    tmp = DST_PNG.with_suffix(".png.tmp")
    shutil.copy2(OUT_BUILD, tmp)
    os.replace(tmp, DST_PNG)

    # manifest.json güncelle
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    for item in manifest["assets"]:
        if item["key"] == "env_cat_01":
            item["visible_w"] = vw
            item["visible_h"] = vh
            item["orientation"] = "front"
            item["hazard_class"] = "LOW_JUMP"
            item["source"] = "original (Blender)"
            item["placeholder"] = False
            break

    tmp_m = MANIFEST_PATH.with_suffix(".json.tmp")
    tmp_m.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    os.replace(tmp_m, MANIFEST_PATH)
    print(f"[CAT] Deployed env_cat_01.png (256x256, visible={vw}x{vh}, LOW_JUMP)")


if __name__ == "__main__":
    main()
