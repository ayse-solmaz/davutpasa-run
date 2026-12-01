"""
Aşama C — Gökyüzü, Ufuk, Zemin, Kaldırım ve 15 Yol Kenarı Dekoru Atomik Dağıtım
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
BUILD_GROUND = ROOT / "tools" / "_build" / "stage_c" / "ground"
BUILD_ENV = ROOT / "tools" / "_build" / "stage_c" / "environment"
ASSETS_DIR = ROOT / "assets"
MANIFEST_PATH = ASSETS_DIR / "manifest.json"


def atomic_copy(src: Path, dst: Path) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    tmp = dst.with_suffix(dst.suffix + ".tmp")
    shutil.copy2(src, tmp)
    os.replace(tmp, dst)


def main() -> None:
    manifest: dict[str, Any] = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    manifest["phase"] = "Stage C (Sky, Skyline, Ground, Sidewalk & 15 Roadside Decors)"
    by_key = {a["key"]: a for a in manifest["assets"]}

    # 1. Sky, Skyline, Ground, Sidewalk (16 PNG)
    g_count = 0
    for png in sorted(BUILD_GROUND.glob("*.png")):
        key = png.stem
        rel = f"assets/images/ground/{png.name}"
        atomic_copy(png, ROOT / rel)
        with Image.open(ROOT / rel) as im:
            w, h = im.size
        entry = {
            "key": key,
            "path": rel,
            "type": "image",
            "category": "ground",
            "width": w,
            "height": h,
            "anchor": {"x": 0.5, "y": 0.5, "px": [w // 2, h // 2]},
            "orientation": "tile",
            "source": "original (Python/Pillow)",
            "placeholder": False,
        }
        if key in by_key:
            by_key[key].update(entry)
        else:
            manifest["assets"].append(entry)
            by_key[key] = entry
        g_count += 1

    # 2. 15 deco_* (DIŞ HATSIZ, alt-orta çapa <= 2 px, DECOR)
    d_count = 0
    for png in sorted(BUILD_ENV.glob("*.png")):
        key = png.stem
        rc.snap_bottom_to_canvas(png, pad_px=rc.BOTTOM_PAD_PX)
        with Image.open(png) as im:
            w, h = im.size
        vw, vh = rc.measure_alpha_bbox(png)
        rel = f"assets/images/environment/{png.name}"
        atomic_copy(png, ROOT / rel)
        entry = {
            "key": key,
            "path": rel,
            "type": "image",
            "category": "environment",
            "width": w,
            "height": h,
            "visible_w": vw,
            "visible_h": vh,
            "hazard_class": "DECOR",
            "anchor": {"x": 0.5, "y": 1.0, "px": [w // 2, h]},
            "orientation": "front",
            "source": "original (Blender)",
            "placeholder": False,
        }
        if key in by_key:
            by_key[key].update(entry)
        else:
            manifest["assets"].append(entry)
            by_key[key] = entry
        d_count += 1

    tmp_m = MANIFEST_PATH.with_suffix(".json.tmp")
    tmp_m.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    os.replace(tmp_m, MANIFEST_PATH)
    print(f"[STAGE C] Deployed {g_count} sky/skyline/ground/sidewalk + {d_count} deco_* assets")


if __name__ == "__main__":
    main()
