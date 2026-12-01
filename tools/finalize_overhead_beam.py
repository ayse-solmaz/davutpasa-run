"""
Fix 2 — env_overhead_beam_01 (HIGH_DUCK) Son İşleme + Atomik Dağıtım
- #1B1F2A 2 px dış hat ekler
- Üst kenara hizalar (top_gap = 1 px <= 4 px, alt kısım tamamen şeffaf boşluk)
- assets/images/environment/env_overhead_beam_01.png olarak atomik taşır
- manifest.json'a hazard_class: HIGH_DUCK, visible_w, visible_h yazar
"""

from __future__ import annotations

import json
import os
import shutil
import sys
from pathlib import Path
from typing import Any

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import render_config as rc

ROOT = rc.ROOT
BUILD_PNG = ROOT / "tools" / "_build" / "overhead" / "env_overhead_beam_01.png"
ASSETS_DIR = ROOT / "assets"
MANIFEST_PATH = ASSETS_DIR / "manifest.json"


def snap_top_to_canvas(png_path: Path, pad_px: int = 1) -> None:
    with Image.open(png_path) as raw:
        im = raw.convert("RGBA")
        bbox = im.getbbox()
        if not bbox:
            return
        w, h = im.size
        dy = pad_px - bbox[1]
        if dy == 0:
            return
        out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        out.paste(im, (0, dy))
        out.save(png_path, format="PNG", optimize=True)


def atomic_copy(src: Path, dst: Path) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    tmp = dst.with_suffix(dst.suffix + ".tmp")
    shutil.copy2(src, tmp)
    os.replace(tmp, dst)


def main() -> None:
    rc.apply_dark_outline(BUILD_PNG, thickness=rc.OUTLINE_PX_256)
    snap_top_to_canvas(BUILD_PNG, pad_px=1)

    with Image.open(BUILD_PNG) as im:
        w, h = im.size
        bbox = im.getbbox()
        top_gap = bbox[1]
        bot_gap = h - bbox[3]
        vw = bbox[2] - bbox[0]
        vh = bbox[3] - bbox[1]

    print(f"[HIGH_DUCK] env_overhead_beam_01 | {w}x{h} | visible={vw}x{vh} | top_gap={top_gap}px | bottom_gap={bot_gap}px")
    rel = "assets/images/environment/env_overhead_beam_01.png"
    atomic_copy(BUILD_PNG, ROOT / rel)

    manifest: dict[str, Any] = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    by_key = {a["key"]: a for a in manifest["assets"]}
    entry = {
        "key": "env_overhead_beam_01",
        "path": rel,
        "type": "image",
        "category": "environment",
        "width": w,
        "height": h,
        "visible_w": vw,
        "visible_h": vh,
        "hazard_class": "HIGH_DUCK",
        "anchor": {"x": 0.5, "y": 1.0, "px": [w // 2, h]},
        "orientation": "front",
        "source": "original (Blender)",
        "placeholder": False,
    }
    if "env_overhead_beam_01" in by_key:
        by_key["env_overhead_beam_01"].update(entry)
    else:
        manifest["assets"].append(entry)

    tmp_m = MANIFEST_PATH.with_suffix(".json.tmp")
    tmp_m.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    os.replace(tmp_m, MANIFEST_PATH)
    print("[DEPLOY] Atomically deployed env_overhead_beam_01 and updated manifest.json")


if __name__ == "__main__":
    main()
