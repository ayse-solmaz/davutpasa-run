"""
Aşama B — Öğrenci Kalabalığı Son İşleme (Atomik Dağıtım + Manifest)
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
BUILD_DIR = ROOT / "tools" / "_build" / "stage_b" / "environment"
ASSETS_DIR = ROOT / "assets"
MANIFEST_PATH = ASSETS_DIR / "manifest.json"


def atomic_copy(src: Path, dst: Path) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    tmp = dst.with_suffix(dst.suffix + ".tmp")
    shutil.copy2(src, tmp)
    os.replace(tmp, dst)


def main() -> None:
    manifest: dict[str, Any] = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    manifest["phase"] = "Stage B (Ambient Student Crowds + Dense Crowd Hazards)"
    by_key = {a["key"]: a for a in manifest["assets"]}

    deployed = 0
    for png in sorted(BUILD_DIR.glob("*.png")):
        key = png.stem
        is_hazard = key.startswith("env_crowd")
        if is_hazard:
            rc.apply_dark_outline(png, thickness=rc.OUTLINE_PX_256)
        rc.snap_bottom_to_canvas(png, pad_px=rc.BOTTOM_PAD_PX)
        with Image.open(png) as im:
            w, h = im.size
        vw, vh = rc.measure_alpha_bbox(png)
        hclass = "HIGH_BLOCK" if is_hazard else "DECOR"
        print(f"[CROWD] {key:22s} | {w}x{h} | {hclass:10s} | visible={vw}x{vh}")

        rel = f"assets/images/environment/{png.name}"
        atomic_copy(png, ROOT / rel)
        deployed += 1

        entry = {
            "key": key,
            "path": rel,
            "type": "image",
            "category": "environment",
            "width": w,
            "height": h,
            "visible_w": vw,
            "visible_h": vh,
            "hazard_class": hclass,
            "anchor": {"x": 0.5, "y": 1.0, "px": [w // 2, h]},
            "orientation": "front",
            "source": "original (Blender)",
            "placeholder": False,
        }
        if key == "env_crowd_01":
            entry["height_exempt"] = True  # 3 kişilik küçük grup (şeridi genişlik olarak doldurur)

        if key in by_key:
            by_key[key].update(entry)
        else:
            manifest["assets"].append(entry)
            by_key[key] = entry

    # crowd_01..05 için 2 karelik animasyon tanımları ekle
    for i in range(1, 6):
        cid = f"crowd_{i:02d}"
        manifest["animations"][f"{cid}_walk"] = {
            "character": cid,
            "animation": "walk",
            "frames": [f"{cid}_walk_00", f"{cid}_walk_01"],
            "frame_count": 2,
            "fps": 4,
            "loop": True,
            "anchor": {"x": 0.5, "y": 1.0, "px": [64, 256]},
        }

    tmp_m = MANIFEST_PATH.with_suffix(".json.tmp")
    tmp_m.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    os.replace(tmp_m, MANIFEST_PATH)
    print(f"[STAGE B] Deployed {deployed} crowd assets and updated manifest.json")


if __name__ == "__main__":
    main()
